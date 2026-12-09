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
  printf '%s [%s]: ' "${prompt}" "${default}" >&2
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
  local default="${2:-n}"
  local hint="y/N"
  if [[ "${default,,}" == "y" ]]; then
    hint="Y/n"
  fi
  local answer=""
  printf '%s (%s): ' "${prompt}" "${hint}" >&2
  if ! IFS= read -r answer; then
    answer=""
  fi
  answer="${answer:-$default}"
  case "${answer,,}" in
    y|yes) return 0 ;;
    *) return 1 ;;
  esac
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
  mkdir -p -- "${repo_root}/data/navidrome" "${music_dir}" "${playlists_dir}"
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
