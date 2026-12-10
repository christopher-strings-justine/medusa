#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Standalone installer for Medusa (Navidrome).

Options:
  --non-interactive       Use defaults / CLI flags without prompting
  --skip-up               Write .env and prepare directories without starting Docker
  --music-dir PATH        Host path to music library (default: ./music)
  --playlists-dir PATH    Host path to playlists directory (default: ./playlists)
  --port PORT             Host port to bind (default: 4533)
  --bind-ip IP            Host IP to bind (default: 127.0.0.1)
  --puid UID              Container user ID (default: current user ID)
  --pgid GID              Container group ID (default: current group ID)
  --tailscale-funnel      Enable Tailscale Funnel on the Navidrome port
  --no-tailscale-funnel   Disable Tailscale Funnel (default)
  -h, --help              Show this help message
EOF
}

NON_INTERACTIVE=0
SKIP_UP=0
MUSIC_DIR=""
PLAYLISTS_DIR=""
PORT=""
BIND_IP="0.0.0.0"
PUID=""
PGID=""
ENABLE_FUNNEL=""

if [[ ! -f "${SCRIPT_DIR}/advanced.conf" && -f "${SCRIPT_DIR}/advanced.conf.example" ]]; then
  cp "${SCRIPT_DIR}/advanced.conf.example" "${SCRIPT_DIR}/advanced.conf"
fi
if [[ -f "${SCRIPT_DIR}/advanced.conf" ]]; then
  # shellcheck disable=SC1091
  source "${SCRIPT_DIR}/advanced.conf"
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --non-interactive)
      NON_INTERACTIVE=1
      shift
      ;;
    --skip-up)
      SKIP_UP=1
      shift
      ;;
    --music-dir)
      [[ $# -ge 2 ]] || medusa_die "--music-dir requires a value"
      MUSIC_DIR="$2"
      shift 2
      ;;
    --playlists-dir)
      [[ $# -ge 2 ]] || medusa_die "--playlists-dir requires a value"
      PLAYLISTS_DIR="$2"
      shift 2
      ;;
    --port)
      [[ $# -ge 2 ]] || medusa_die "--port requires a value"
      PORT="$2"
      shift 2
      ;;
    --bind-ip)
      [[ $# -ge 2 ]] || medusa_die "--bind-ip requires a value"
      BIND_IP="$2"
      shift 2
      ;;
    --puid)
      [[ $# -ge 2 ]] || medusa_die "--puid requires a value"
      PUID="$2"
      shift 2
      ;;
    --pgid)
      [[ $# -ge 2 ]] || medusa_die "--pgid requires a value"
      PGID="$2"
      shift 2
      ;;
    --tailscale-funnel)
      ENABLE_FUNNEL="yes"
      shift
      ;;
    --no-tailscale-funnel)
      ENABLE_FUNNEL="no"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      medusa_die "Unknown option: $1"
      ;;
  esac
done

DEFAULT_MUSIC_DIR="${SCRIPT_DIR}/music"
DEFAULT_PLAYLISTS_DIR="${SCRIPT_DIR}/playlists"
DEFAULT_PORT="4533"
DEFAULT_PUID="$(id -u 2>/dev/null || echo 1000)"
DEFAULT_PGID="$(id -g 2>/dev/null || echo 1000)"

if [[ "${NON_INTERACTIVE}" -eq 0 ]]; then
  if [[ -z "${MUSIC_DIR}" ]]; then
    MUSIC_DIR="$(medusa_prompt_default "Music library directory or mount path" "${DEFAULT_MUSIC_DIR}")"
  fi
  if [[ -z "${PLAYLISTS_DIR}" ]]; then
    PLAYLISTS_DIR="$(medusa_prompt_default "Playlists directory path" "${DEFAULT_PLAYLISTS_DIR}")"
  fi
  if [[ -z "${ENABLE_FUNNEL}" ]]; then
    if medusa_prompt_yes_no "Expose Navidrome via Tailscale Funnel?" "y"; then
      ENABLE_FUNNEL="yes"
    else
      ENABLE_FUNNEL="no"
    fi
  fi
fi

MUSIC_DIR="$(medusa_normalize_path "${MUSIC_DIR:-${DEFAULT_MUSIC_DIR}}")"
PLAYLISTS_DIR="$(medusa_normalize_path "${PLAYLISTS_DIR:-${DEFAULT_PLAYLISTS_DIR}}")"
PORT="${PORT:-${DEFAULT_PORT}}"
PUID="${PUID:-${DEFAULT_PUID}}"
PGID="${PGID:-${DEFAULT_PGID}}"
ENABLE_FUNNEL="${ENABLE_FUNNEL:-no}"

medusa_validate_port "${PORT}"
medusa_validate_uint "${PUID}" "PUID"
medusa_validate_uint "${PGID}" "PGID"
medusa_validate_ip "${BIND_IP}"

medusa_ensure_dirs "${SCRIPT_DIR}" "${MUSIC_DIR}" "${PLAYLISTS_DIR}" "${NON_INTERACTIVE}"
medusa_write_env "${SCRIPT_DIR}/.env" "${PUID}" "${PGID}" "${PORT}" "${BIND_IP}" "${MUSIC_DIR}" "${PLAYLISTS_DIR}"

echo "Wrote ${SCRIPT_DIR}/.env"

if [[ "${SKIP_UP}" -eq 0 ]]; then
  medusa_ensure_docker_running
  "${MEDUSA_DOCKER_COMPOSE_CMD[@]}" --project-directory "${SCRIPT_DIR}" -f "${SCRIPT_DIR}/docker-compose.yml" up -d
  echo "medusa (Navidrome) is running: http://localhost:${PORT}/app/#/settings"
  if [[ "${ENABLE_FUNNEL}" == "yes" ]]; then
    if command -v tailscale >/dev/null 2>&1; then
      tailscale funnel --bg "${PORT}" || echo "Warning: tailscale funnel failed; configure manually with: tailscale funnel --bg ${PORT}" >&2
    else
      echo "Warning: tailscale CLI not found; skipping Funnel setup." >&2
    fi
  fi
fi
