#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "${SCRIPT_DIR}/lib/common.sh"

DRY_RUN=0
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=1
if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "DRY_RUN: docker compose -f ${SCRIPT_DIR}/docker-compose.yml down"
  exit 0
fi
medusa_ensure_docker_running
"${MEDUSA_DOCKER_COMPOSE_CMD[@]}" --project-directory "${SCRIPT_DIR}" -f "${SCRIPT_DIR}/docker-compose.yml" down
echo "Uninstalled medusa container (external music/playlists were not touched)."
