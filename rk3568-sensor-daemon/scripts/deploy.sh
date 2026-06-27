#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# --- configurable deploy targets ---
RK3568_HOST="${RK3568_HOST:-192.168.30.10}"
RK3568_USER="${RK3568_USER:-root}"
RK3568_PORT="${RK3568_PORT:-22}"
RK3568_TARGET_DIR="${RK3568_TARGET_DIR:-/opt/sensor_daemon}"
RK3568_BUILD_ROOT="${RK3568_BUILD_ROOT:-/opt/sensor_daemon-build}"
RK3568_SSH_BIND="${RK3568_SSH_BIND:-192.168.30.128}"

SSH=(ssh -p "${RK3568_PORT}" -b "${RK3568_SSH_BIND}" "${RK3568_USER}@${RK3568_HOST}")
SCP=(scp -P "${RK3568_PORT}" -o "BindAddress=${RK3568_SSH_BIND}")
TAR_PATH="$(mktemp /tmp/sensor_daemon_src.XXXXXX.tar.gz)"
trap 'rm -f "${TAR_PATH}"' EXIT

echo "[deploy] checking local source..."
if grep -q 'gpio=%d' "${ROOT_DIR}/src/sensor_daemon.c"; then
    echo "[deploy] ERROR: local source still prints gpio= in config log" >&2
    exit 1
fi
if ! grep -q '1.0.3-burst-i2c' "${ROOT_DIR}/src/sensor_daemon.c"; then
    echo "[deploy] ERROR: local build id marker missing" >&2
    exit 1
fi
if ! grep -q 'i2c_rdwr_read_bytes' "${ROOT_DIR}/src/i2c_mpu6050.c"; then
    echo "[deploy] ERROR: local source missing I2C burst read code" >&2
    exit 1
fi

echo "[deploy] packing source..."
tar -C "${ROOT_DIR}" -czf "${TAR_PATH}" \
    --exclude='./build-*' \
    --exclude='./staging' \
    --exclude='./ota' \
    --exclude='./.git' \
    .

echo "[deploy] target board: ${RK3568_USER}@${RK3568_HOST}:${RK3568_PORT}"
echo "[deploy] install dir:   ${RK3568_TARGET_DIR}"
echo "[deploy] build dir:     ${RK3568_BUILD_ROOT}"

echo "[deploy] wiping old source tree on board and uploading..."
"${SSH[@]}" "rm -rf '${RK3568_BUILD_ROOT}' && mkdir -p '${RK3568_BUILD_ROOT}'"
"${SCP[@]}" "${TAR_PATH}" "${RK3568_USER}@${RK3568_HOST}:/tmp/sensor_daemon_src.tar.gz"
"${SSH[@]}" \
    "tar -xzf /tmp/sensor_daemon_src.tar.gz -C '${RK3568_BUILD_ROOT}' && rm -f /tmp/sensor_daemon_src.tar.gz"

echo "[deploy] building natively on board (clean)..."
"${SSH[@]}" bash -s <<EOF
set -euo pipefail

BUILD_ROOT='${RK3568_BUILD_ROOT}'
TARGET_DIR='${RK3568_TARGET_DIR}'
BUILD_DIR="\${BUILD_ROOT}/build-native"
BIN="\${TARGET_DIR}/sensor_daemon"

for tool in gcc cmake make; do
    if ! command -v "\${tool}" >/dev/null 2>&1; then
        echo "[deploy] missing on board: \${tool}" >&2
        exit 1
    fi
done

if ! grep -q '1.0.3-burst-i2c' "\${BUILD_ROOT}/src/sensor_daemon.c"; then
    echo "[deploy] ERROR: board source is stale (build id marker missing)" >&2
    exit 1
fi

rm -rf "\${BUILD_DIR}"
cd "\${BUILD_ROOT}"
cmake -S . -B "\${BUILD_DIR}" \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTS=OFF
cmake --build "\${BUILD_DIR}" -j"\$(nproc)"

mkdir -p "\${TARGET_DIR}"
install -m 755 "\${BUILD_DIR}/sensor_daemon" "\${BIN}"
install -m 644 "\${BUILD_ROOT}/version.json" "\${TARGET_DIR}/"
install -m 755 "\${BUILD_ROOT}/scripts/ota_apply.sh" "\${TARGET_DIR}/"

if strings "\${BIN}" | grep -q 'gpio=%d'; then
    echo "[deploy] ERROR: installed binary still contains old gpio log string" >&2
    exit 1
fi
if strings "\${BIN}" | grep -q 'whoami mismatch'; then
    echo "[deploy] ERROR: installed binary still contains old IMU error string" >&2
    exit 1
fi
if ! strings "\${BIN}" | grep -q '1.0.3-burst-i2c'; then
    echo "[deploy] ERROR: installed binary missing build id 1.0.3-burst-i2c" >&2
    exit 1
fi

cat > "\${TARGET_DIR}/sensor_daemon.service.example" <<'SERVICE'
[Unit]
Description=RK3568 Sensor Daemon
After=network.target

[Service]
Type=simple
WorkingDirectory=/opt/sensor_daemon
ExecStart=/opt/sensor_daemon/sensor_daemon
Restart=on-failure

[Install]
WantedBy=multi-user.target
SERVICE

echo "[deploy] installed binary:"
ls -la "\${BIN}"
echo "[deploy] binary sha256:"
sha256sum "\${BIN}"
echo "[deploy] version.json on board:"
cat "\${TARGET_DIR}/version.json"
EOF

echo "[deploy] done."
echo "  Run ONLY this binary on board:"
echo "    ${RK3568_TARGET_DIR}/sensor_daemon"
echo "  Startup log must contain: build 1.0.3-burst-i2c"
echo "  Do NOT run ${RK3568_BUILD_ROOT}/build-native/sensor_daemon (old copy may linger during dev)"
