#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="${INSTALL_DIR:-/opt/sensor_daemon}"
BACKUP_DIR="${INSTALL_DIR}/backup"
LOG_FILE="${INSTALL_DIR}/diag.log"

usage() {
    echo "Usage: $0 <ota_package.tar.gz>"
    exit 1
}

[[ $# -eq 1 ]] || usage

PKG="$1"
WORK="/tmp/sensor_daemon_ota_$$"
mkdir -p "${WORK}"
trap 'rm -rf "${WORK}"' EXIT

tar -xzf "${PKG}" -C "${WORK}"

PKG_DIR="$(find "${WORK}" -mindepth 1 -maxdepth 1 -type d | head -1)"
if [[ -z "${PKG_DIR}" ]]; then
    echo "Invalid OTA package layout" >&2
    exit 1
fi

NEW_VERSION="$(python3 -c "import json; print(json.load(open('${PKG_DIR}/version.json'))['version'])" 2>/dev/null || echo unknown)"
TS="$(date +%Y%m%d_%H%M%S)"

mkdir -p "${BACKUP_DIR}"
if [[ -x "${INSTALL_DIR}/sensor_daemon" ]]; then
    cp -a "${INSTALL_DIR}/sensor_daemon" "${BACKUP_DIR}/sensor_daemon.${TS}"
fi

mkdir -p "${INSTALL_DIR}"
install -m 755 "${PKG_DIR}/sensor_daemon" "${INSTALL_DIR}/"
install -m 644 "${PKG_DIR}/version.json" "${INSTALL_DIR}/"

echo "[$(date -Iseconds)] OTA applied version ${NEW_VERSION}" >> "${LOG_FILE}" 2>/dev/null || true

if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet sensor_daemon 2>/dev/null; then
    systemctl restart sensor_daemon
    echo "Restarted sensor_daemon service."
else
    echo "OTA complete. Restart sensor_daemon manually if running."
fi

echo "Updated to version ${NEW_VERSION}"
