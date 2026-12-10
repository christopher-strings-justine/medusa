#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat <<'EOF'
Usage: install-parent.sh [OPTIONS]

Parent-stack integration installer for Medusa (Navidrome).

Options:
  --non-interactive       Use defaults / CLI flags without prompting
  --puid UID              Container user ID (default: current user ID)
  --pgid GID              Container group ID (default: current group ID)
  --port PORT             Host port to bind (default: 4533)
  --bind-ip IP            Host IP to bind (default: 127.0.0.1)
  --music-dir PATH        Host path to music library (default: ./music)
  --playlists-dir PATH    Host path to playlists directory (default: ./playlists)
  --out-manifest PATH     Output manifest file path (default: ./medusa.manifest)
  -h, --help              Show this help message
EOF
}

NON_INTERACTIVE=0
PUID=""
PGID=""
PORT=""
BIND_IP=""
MUSIC_DIR=""
PLAYLISTS_DIR=""
OUT_MANIFEST="${SCRIPT_DIR}/medusa.manifest"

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
    --out-manifest)
      [[ $# -ge 2 ]] || medusa_die "--out-manifest requires a value"
      OUT_MANIFEST="$2"
      shift 2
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
DEFAULT_BIND_IP="127.0.0.1"
DEFAULT_PUID="$(id -u 2>/dev/null || echo 1000)"
DEFAULT_PGID="$(id -g 2>/dev/null || echo 1000)"

if [[ "${NON_INTERACTIVE}" -eq 0 ]]; then
  if [[ -z "${MUSIC_DIR}" ]]; then
    MUSIC_DIR="$(medusa_prompt_default "Music library directory or mount path" "${DEFAULT_MUSIC_DIR}")"
  fi
  if [[ -z "${PLAYLISTS_DIR}" ]]; then
    PLAYLISTS_DIR="$(medusa_prompt_default "Playlists directory path" "${DEFAULT_PLAYLISTS_DIR}")"
  fi
fi

MUSIC_DIR="$(medusa_normalize_path "${MUSIC_DIR:-${DEFAULT_MUSIC_DIR}}")"
PLAYLISTS_DIR="$(medusa_normalize_path "${PLAYLISTS_DIR:-${DEFAULT_PLAYLISTS_DIR}}")"
OUT_MANIFEST="$(medusa_normalize_path "${OUT_MANIFEST}")"
PORT="${PORT:-${DEFAULT_PORT}}"
BIND_IP="${BIND_IP:-${DEFAULT_BIND_IP}}"
PUID="${PUID:-${DEFAULT_PUID}}"
PGID="${PGID:-${DEFAULT_PGID}}"

medusa_validate_port "${PORT}"
medusa_validate_uint "${PUID}" "PUID"
medusa_validate_uint "${PGID}" "PGID"
medusa_validate_ip "${BIND_IP}"

medusa_ensure_dirs "${SCRIPT_DIR}" "${MUSIC_DIR}" "${PLAYLISTS_DIR}" "${NON_INTERACTIVE}"
medusa_write_env "${SCRIPT_DIR}/.env" "${PUID}" "${PGID}" "${PORT}" "${BIND_IP}" "${MUSIC_DIR}" "${PLAYLISTS_DIR}"

manifest_dir="$(dirname "${OUT_MANIFEST}")"
mkdir -p -- "${manifest_dir}"
tmp_manifest="$(mktemp "${manifest_dir}/.manifest.tmp.XXXXXX")"

esc_mounts="$(medusa_escape_dq "${MUSIC_DIR}:${PLAYLISTS_DIR}")"

{
  printf 'CHILD_ID=medusa\n'
  printf 'CHILD_NAME=Navidrome\n'
  printf 'CHILD_GROUP="Media Streaming"\n'
  printf 'CONTAINER_NAME=navidrome\n'
  printf 'ICON=navidrome.png\n'
  printf 'INTERNAL_URL=http://navidrome:4533\n'
  printf 'SETTINGS_PATH=/app/#/settings\n'
  printf 'SUBDOMAIN=music\n'
  printf 'HOST_PORT=%s\n' "${PORT}"
  printf 'WIDGET_TYPE=navidrome\n'
  printf 'MOUNT_PATHS="%s"\n' "${esc_mounts}"
  printf 'COMPOSE_FILES="docker-compose.yml:compose.parent.yml"\n'
} > "${tmp_manifest}"

mv -f -- "${tmp_manifest}" "${OUT_MANIFEST}"

echo "Wrote ${SCRIPT_DIR}/.env and ${OUT_MANIFEST}"
