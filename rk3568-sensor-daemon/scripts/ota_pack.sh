#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/build-aarch64"
OTA_DIR="${ROOT_DIR}/ota"
VERSION_FILE="${ROOT_DIR}/version.json"

"${ROOT_DIR}/scripts/build_cross.sh"

if [[ ! -f "${VERSION_FILE}" ]]; then
    echo "version.json not found" >&2
    exit 1
fi

VERSION="$(python3 -c "import json; print(json.load(open('${VERSION_FILE}'))['version'])")"
PRODUCT="$(python3 -c "import json; print(json.load(open('${VERSION_FILE}'))['product'])")"
STAMP="$(date +%Y%m%d_%H%M%S)"
PKG_NAME="${PRODUCT}_${VERSION}_${STAMP}"

rm -rf "${OTA_DIR}/${PKG_NAME}"
mkdir -p "${OTA_DIR}/${PKG_NAME}"

install -m 755 "${BUILD_DIR}/sensor_daemon" "${OTA_DIR}/${PKG_NAME}/"
install -m 644 "${VERSION_FILE}" "${OTA_DIR}/${PKG_NAME}/"
install -m 755 "${ROOT_DIR}/scripts/ota_apply.sh" "${OTA_DIR}/${PKG_NAME}/"

cat > "${OTA_DIR}/${PKG_NAME}/manifest.json" <<EOF
{
  "product": "${PRODUCT}",
  "version": "${VERSION}",
  "created_at": "${STAMP}",
  "files": ["sensor_daemon", "version.json", "ota_apply.sh"]
}
EOF

ARCHIVE="${OTA_DIR}/${PKG_NAME}.tar.gz"
tar -C "${OTA_DIR}" -czf "${ARCHIVE}" "${PKG_NAME}"

echo "OTA package created: ${ARCHIVE}"
echo "Deploy to board and run: ./ota_apply.sh ${PKG_NAME}.tar.gz"
