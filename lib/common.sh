#!/usr/bin/env bash
set -euo pipefail

# Shared helper functions for medusa standalone and parent installers.

medusa_die() {
  echo "Error: $*" >&2
  exit 1
}

medusa_normalize_path() {
  local raw="$1"
  if [[ -z "${raw}" ]]; then
    medusa_die "Path cannot be empty"
  fi
  if [[ "${raw}" == "~" ]]; then
    raw="${HOME}"
  elif [[ "${raw}" == "~/"* ]]; then
    raw="${HOME}/${raw#~/}"
  fi
  while [[ "${#raw}" -gt 1 && "${raw}" == */ ]]; do
    raw="${raw%/}"
  done
  printf '%s\n' "${raw}"
}

medusa_validate_uint() {
  local val="$1"
  local label="$2"
  if [[ ! "${val}" =~ ^[0-9]+$ ]]; then
    medusa_die "${label} must be a non-negative integer (got '${val}')"
  fi
}

medusa_validate_port() {
  local port="$1"
  medusa_validate_uint "${port}" "Port"
  if (( port < 1 || port > 65535 )); then
    medusa_die "Port must be between 1 and 65535 (got '${port}')"
  fi
}

medusa_validate_ip() {
  local ip="$1"
  if [[ -z "${ip}" || "${ip}" =~ [[:space:]\"\'] ]]; then
    medusa_die "Invalid bind IP '${ip}'"
  fi
}

medusa_prompt_default() {
  local prompt="$1"
  local default="$2"
  local answer=""
  printf '%s [default: %s]: ' "${prompt}" "${default}" >&2
  if ! IFS= read -r answer; then
    answer=""
  fi
  if [[ -z "${answer}" ]]; then
    printf '%s\n' "${default}"
  else
    printf '%s\n' "${answer}"
  fi
}

medusa_prompt_yes_no() {
  local prompt="$1"
  local default="${2:-y}"
  local hint="Y/n"
  local answer=""
  printf '%s [%s]: ' "${prompt}" "${hint}" >&2
  if ! IFS= read -r answer; then
    answer=""
  fi
  answer="${answer:-$default}"
  case "${answer,,}" in
    y|yes) return 0 ;;
    *) return 1 ;;
  esac
}

MEDUSA_DOCKER_COMPOSE_CMD=(docker compose)

medusa_ensure_docker_running() {
  if ! command -v docker >/dev/null 2>&1; then
    echo "Docker not found. Attempting to install Docker & Docker Compose..."
    if command -v apt-get >/dev/null 2>&1; then
      sudo apt-get update && sudo apt-get install -y docker.io docker-compose-v2 || sudo apt-get install -y docker.io docker-compose-plugin
    elif command -v pacman >/dev/null 2>&1; then
      sudo pacman -Sy --noconfirm docker docker-compose
    elif command -v dnf >/dev/null 2>&1; then
      sudo dnf install -y docker docker-compose-plugin
    elif command -v zypper >/dev/null 2>&1; then
      sudo zypper install -y docker docker-compose
    else
      medusa_die "Unsupported package manager. Please install Docker and Docker Compose manually."
    fi
  fi

  if ! docker info >/dev/null 2>&1; then
    if [[ ! -S /var/run/docker.sock ]]; then
      echo "Docker daemon is not running. Starting docker service..."
      if command -v systemctl >/dev/null 2>&1; then
        sudo systemctl enable --now docker
      elif command -v service >/dev/null 2>&1; then
        sudo service docker start
      fi
      for _ in 1 2 3 4 5; do
        [[ -S /var/run/docker.sock ]] && break
        sleep 1
      done
    fi
  fi

  if docker info >/dev/null 2>&1; then
    MEDUSA_DOCKER_COMPOSE_CMD=(docker compose)
  elif sudo docker info >/dev/null 2>&1; then
    MEDUSA_DOCKER_COMPOSE_CMD=(sudo docker compose)
    echo "Note: Using 'sudo docker compose' (run 'sudo usermod -aG docker \$USER' for rootless access)."
  else
    medusa_die "Docker daemon is not reachable at /var/run/docker.sock."
  fi
}

medusa_escape_dq() {
  local val="$1"
  val="${val//\\/\\\\}"
  val="${val//\"/\\\"}"
  val="${val//\$/\\$}"
  val="${val//\`/\\\`}"
  printf '%s' "${val}"
}

medusa_ensure_dirs() {
  local repo_root="$1"
  local music_dir="$2"
  local playlists_dir="$3"
  local non_interactive="${4:-1}"

  mkdir -p -- "${repo_root}/data/navidrome" "${music_dir}" "${playlists_dir}"
  [[ -r "${music_dir}" ]] || medusa_die "Music path '${music_dir}' is not readable."
  [[ -r "${playlists_dir}" ]] || medusa_die "Playlists path '${playlists_dir}' is not readable."

  if [[ "${non_interactive}" -eq 0 ]] && command -v findmnt >/dev/null 2>&1; then
    local fs_target
    fs_target="$(findmnt -T "${music_dir}" -no TARGET 2>/dev/null || true)"
    if [[ ( "${music_dir}" == /mnt/* || "${music_dir}" == /media/* ) && "${fs_target}" == "/" ]]; then
      if ! medusa_prompt_yes_no "Warning: '${music_dir}' is on '/' (external drive may not be mounted). Continue anyway?" "y"; then
        medusa_die "Aborted: mount '${music_dir}' first and re-run."
      fi
    fi
  fi

  if command -v df >/dev/null 2>&1; then
    local disk_info
    disk_info="$(df -hP "${music_dir}" 2>/dev/null | awk 'NR==2 {print $2 " total, " $4 " free on " $6}' || true)"
    if [[ -n "${disk_info}" ]]; then
      echo "Mount reachable: ${music_dir} (${disk_info})"
    fi
  fi
}

medusa_write_env() {
  local env_file="$1"
  local puid="$2"
  local pgid="$3"
  local port="$4"
  local bind_ip="$5"
  local music_dir="$6"
  local playlists_dir="$7"

  local env_dir tmp_file
  env_dir="$(dirname "${env_file}")"
  mkdir -p -- "${env_dir}"
  tmp_file="$(mktemp "${env_dir}/.env.tmp.XXXXXX")"

  local esc_music esc_playlists
  esc_music="$(medusa_escape_dq "${music_dir}")"
  esc_playlists="$(medusa_escape_dq "${playlists_dir}")"

  {
    printf 'PUID=%s\n' "${puid}"
    printf 'PGID=%s\n' "${pgid}"
    printf 'NAVIDROME_PORT=%s\n' "${port}"
    printf 'NAVIDROME_BIND_IP=%s\n' "${bind_ip}"
    printf 'MUSIC_DIR="%s"\n' "${esc_music}"
    printf 'PLAYLISTS_DIR="%s"\n' "${esc_playlists}"
    printf 'ND_SCANSCHEDULE=1h\n'
    printf 'ND_LOGLEVEL=info\n'
    printf 'ND_SESSIONTIMEOUT=24h\n'
    printf 'ND_BASEURL=\n'
  } > "${tmp_file}"

  mv -f -- "${tmp_file}" "${env_file}"
}
