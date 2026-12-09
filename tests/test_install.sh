#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

MUSIC_DIR="/tmp/medusa test music"
PLAYLISTS_DIR="/tmp/medusa test playlists"
MANIFEST_PATH="/tmp/medusa.manifest"
ENV_FILE="${REPO_ROOT}/.env"
ENV_BACKUP="/tmp/medusa.env.backup.$$"
HAD_ENV=0

if [[ -f "${ENV_FILE}" ]]; then
  cp "${ENV_FILE}" "${ENV_BACKUP}"
  HAD_ENV=1
fi

cleanup() {
  rm -rf "/tmp/medusa test music" "/tmp/medusa test playlists" /tmp/medusa* || true
  if [[ "${HAD_ENV}" -eq 1 && -f "${ENV_BACKUP}" ]]; then
    mv "${ENV_BACKUP}" "${ENV_FILE}"
  elif [[ "${HAD_ENV}" -eq 0 ]]; then
    rm -f "${ENV_FILE}"
  fi
}
trap cleanup EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

assert_file_contains() {
  local file="$1"
  local expected="$2"
  grep -Fq -- "${expected}" "${file}" || fail "Expected '${expected}' in ${file}"
}

assert_file_not_contains() {
  local file="$1"
  local unexpected="$2"
  if grep -Fq -- "${unexpected}" "${file}"; then
    fail "Did not expect '${unexpected}' in ${file}"
  fi
}

assert_no_duplicate_keys() {
  local file="$1"
  local dupes
  dupes="$(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "${file}" | cut -d= -f1 | sort | uniq -d || true)"
  if [[ -n "${dupes}" ]]; then
    fail "Duplicate keys found in ${file}: ${dupes}"
  fi
}

echo "[1/5] Checking script existence, permissions, headers, and bash syntax..."
for script in "${REPO_ROOT}/install.sh" "${REPO_ROOT}/install-parent.sh" "${REPO_ROOT}/lib/common.sh"; do
  [[ -f "${script}" ]] || fail "Missing script: ${script}"
  [[ -x "${script}" ]] || fail "Script is not executable: ${script}"
  head -n 1 "${script}" | grep -qx '#!/usr/bin/env bash' || fail "Missing #!/usr/bin/env bash in ${script}"
  assert_file_contains "${script}" "set -euo pipefail"
  bash -n "${script}" || fail "Syntax error in ${script}"
done

echo "[2/5] Testing standalone mode (install.sh)..."
mkdir -p "${MUSIC_DIR}" "${PLAYLISTS_DIR}"
"${REPO_ROOT}/install.sh" \
  --non-interactive \
  --skip-up \
  --music-dir "${MUSIC_DIR}/" \
  --playlists-dir "${PLAYLISTS_DIR}/" \
  --port 4533 \
  --puid 1000 \
  --pgid 1000

[[ -f "${ENV_FILE}" ]] || fail ".env was not created by install.sh"
assert_file_contains "${ENV_FILE}" "PUID=1000"
assert_file_contains "${ENV_FILE}" "PGID=1000"
assert_file_contains "${ENV_FILE}" "NAVIDROME_PORT=4533"
assert_file_contains "${ENV_FILE}" "MUSIC_DIR=\"${MUSIC_DIR}\""
assert_file_contains "${ENV_FILE}" "PLAYLISTS_DIR=\"${PLAYLISTS_DIR}\""
assert_file_not_contains "${ENV_FILE}" "/home/iloveyou"
assert_file_not_contains "${REPO_ROOT}/docker-compose.yml" "/home/iloveyou"
assert_file_not_contains "${REPO_ROOT}/docker-compose.yml" "version:"
assert_no_duplicate_keys "${ENV_FILE}"

docker compose --project-directory "${REPO_ROOT}" -f "${REPO_ROOT}/docker-compose.yml" config -q
STANDALONE_CFG="$(docker compose --project-directory "${REPO_ROOT}" -f "${REPO_ROOT}/docker-compose.yml" config)"
echo "${STANDALONE_CFG}" | grep -Fq "medusa_net:" || fail "Standalone compose config does not include medusa_net"
if echo "${STANDALONE_CFG}" | grep -Fq "homelab_net:"; then
  fail "Standalone compose config should not include homelab_net"
fi

echo "[3/5] Testing parent mode (install-parent.sh)..."
"${REPO_ROOT}/install-parent.sh" \
  --non-interactive \
  --music-dir "${MUSIC_DIR}/" \
  --playlists-dir "${PLAYLISTS_DIR}/" \
  --port 4533 \
  --bind-ip 127.0.0.1 \
  --puid 1000 \
  --pgid 1000 \
  --out-manifest "${MANIFEST_PATH}"

[[ -f "${ENV_FILE}" ]] || fail ".env was not created by install-parent.sh"
[[ -f "${MANIFEST_PATH}" ]] || fail "Manifest was not created at ${MANIFEST_PATH}"
assert_file_not_contains "${REPO_ROOT}/compose.parent.yml" "version:"

assert_file_contains "${ENV_FILE}" "PUID=1000"
assert_file_contains "${ENV_FILE}" "PGID=1000"
assert_file_contains "${ENV_FILE}" "NAVIDROME_PORT=4533"
assert_file_contains "${ENV_FILE}" "NAVIDROME_BIND_IP=127.0.0.1"
assert_file_contains "${ENV_FILE}" "MUSIC_DIR=\"${MUSIC_DIR}\""
assert_file_contains "${ENV_FILE}" "PLAYLISTS_DIR=\"${PLAYLISTS_DIR}\""

docker compose --project-directory "${REPO_ROOT}" \
  -f "${REPO_ROOT}/docker-compose.yml" \
  -f "${REPO_ROOT}/compose.parent.yml" \
  config -q

PARENT_CFG="$(docker compose --project-directory "${REPO_ROOT}" \
  -f "${REPO_ROOT}/docker-compose.yml" \
  -f "${REPO_ROOT}/compose.parent.yml" \
  config)"
echo "${PARENT_CFG}" | grep -Fq "homelab_net:" || fail "Parent compose config does not include homelab_net"
echo "${PARENT_CFG}" | grep -Fq "external: true" || fail "Parent compose config does not mark homelab_net as external"

assert_file_contains "${MANIFEST_PATH}" "CHILD_ID=medusa"
assert_file_contains "${MANIFEST_PATH}" "CHILD_NAME=Navidrome"
assert_file_contains "${MANIFEST_PATH}" 'CHILD_GROUP="Media Streaming"'
assert_file_contains "${MANIFEST_PATH}" "CONTAINER_NAME=navidrome"
assert_file_contains "${MANIFEST_PATH}" "ICON=navidrome.png"
assert_file_contains "${MANIFEST_PATH}" "INTERNAL_URL=http://navidrome:4533"
assert_file_contains "${MANIFEST_PATH}" "SETTINGS_PATH=/app/#/settings"
assert_file_contains "${MANIFEST_PATH}" "SUBDOMAIN=music"
assert_file_contains "${MANIFEST_PATH}" "HOST_PORT=4533"
assert_file_contains "${MANIFEST_PATH}" "WIDGET_TYPE=navidrome"
assert_file_contains "${MANIFEST_PATH}" "MOUNT_PATHS=\"${MUSIC_DIR}:${PLAYLISTS_DIR}\""
assert_file_contains "${MANIFEST_PATH}" 'COMPOSE_FILES="docker-compose.yml:compose.parent.yml"'
assert_no_duplicate_keys "${MANIFEST_PATH}"

echo "[4/5] Testing idempotency of install-parent.sh..."
cp "${ENV_FILE}" "/tmp/medusa.env.first"
cp "${MANIFEST_PATH}" "/tmp/medusa.manifest.first"

"${REPO_ROOT}/install-parent.sh" \
  --non-interactive \
  --music-dir "${MUSIC_DIR}/" \
  --playlists-dir "${PLAYLISTS_DIR}/" \
  --port 4533 \
  --bind-ip 127.0.0.1 \
  --puid 1000 \
  --pgid 1000 \
  --out-manifest "${MANIFEST_PATH}"

diff -u "/tmp/medusa.env.first" "${ENV_FILE}" || fail ".env changed on second install-parent.sh run"
diff -u "/tmp/medusa.manifest.first" "${MANIFEST_PATH}" || fail "manifest changed on second install-parent.sh run"
assert_no_duplicate_keys "${ENV_FILE}"
assert_no_duplicate_keys "${MANIFEST_PATH}"

echo "[5/5] Testing invocation from available shells..."
if command -v fish >/dev/null 2>&1; then
  fish -c "cd '${REPO_ROOT}'; ./install.sh --help >/dev/null; and ./install-parent.sh --help >/dev/null" || fail "Failed when invoked from fish"
fi

echo "ALL TESTS PASSED"
