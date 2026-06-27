#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${RK3568_CROSS_IMAGE:-rk3568-cross:latest}"
BUILD_DIR="${BUILD_DIR:-${ROOT_DIR}/build-aarch64-cross}"
SYSROOT_DIR="${ROOT_DIR}/sysroot"

RK3568_HOST="${RK3568_HOST:-192.168.30.10}"
RK3568_USER="${RK3568_USER:-root}"
RK3568_PORT="${RK3568_PORT:-22}"
RK3568_SSH_BIND="${RK3568_SSH_BIND:-192.168.30.128}"
RK3568_TARGET_DIR="${RK3568_TARGET_DIR:-/opt/sensor_daemon}"

DO_DEPLOY=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --deploy) DO_DEPLOY=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--deploy]"
            echo "  --deploy  scp binary to board and run remote ldd check"
            exit 0
            ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

if ! command -v docker >/dev/null 2>&1; then
    echo "[cross] ERROR: docker not found. Install: sudo apt-get install -y docker.io" >&2
    exit 127
fi

if [[ ! -d "${SYSROOT_DIR}/lib" || ! -d "${SYSROOT_DIR}/usr/lib" ]]; then
    echo "[cross] ERROR: sysroot missing. Run first:" >&2
    echo "  ./scripts/sync_sysroot.sh" >&2
    exit 1
fi

echo "[cross] building Docker image ${IMAGE} (toolchain + board sysroot)..."
docker build -f "${ROOT_DIR}/docker/Dockerfile" -t "${IMAGE}" "${ROOT_DIR}"

echo "[cross] cross-compiling sensor_daemon (inside container)..."
docker run --rm \
    -v "${ROOT_DIR}:/src" \
    -w /src \
    "${IMAGE}" \
    bash -c '
set -euo pipefail
BUILD_DIR=/src/build-aarch64-cross
TOOLCHAIN=/src/cmake/toolchain-aarch64.cmake

echo "[cross] container tools:"
command -v make cmake aarch64-linux-gnu-gcc
make --version | head -1
aarch64-linux-gnu-gcc --version | head -1

rm -rf "${BUILD_DIR}"
cmake -S /src -B "${BUILD_DIR}" \
    -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN}" \
    -DCMAKE_MAKE_PROGRAM=/usr/bin/make \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTS=OFF
cmake --build "${BUILD_DIR}" -j"$(nproc)"
'

BIN="${BUILD_DIR}/sensor_daemon"
if [[ ! -x "${BIN}" ]]; then
    echo "[cross] ERROR: binary not found: ${BIN}" >&2
    exit 1
fi

echo "[cross] host-side checks..."
file "${BIN}"
if strings "${BIN}" | grep -q 'GLIBC_2.34'; then
    echo "[cross] ERROR: binary requires GLIBC_2.34 (KickPi is 2.31)" >&2
    exit 1
fi

echo "[cross] NEEDED (readelf via container):"
docker run --rm -v "${ROOT_DIR}:/src" -w /src "${IMAGE}" \
    aarch64-linux-gnu-readelf -d build-aarch64-cross/sensor_daemon | grep NEEDED

echo "[cross] GLIBC (max):"
strings "${BIN}" | grep '^GLIBC_' | sort -V | tail -5

echo "[cross] build OK: ${BIN}"

if [[ "${DO_DEPLOY}" -eq 0 ]]; then
    cat <<EOF

Deploy manually:
  scp -P ${RK3568_PORT} -o BindAddress=${RK3568_SSH_BIND} \\
    ${BIN} ${RK3568_USER}@${RK3568_HOST}:${RK3568_TARGET_DIR}/sensor_daemon

Verify on board:
  ssh -p ${RK3568_PORT} -b ${RK3568_SSH_BIND} ${RK3568_USER}@${RK3568_HOST} \\
    "ldd ${RK3568_TARGET_DIR}/sensor_daemon"
EOF
    exit 0
fi

echo "[cross] deploying to ${RK3568_USER}@${RK3568_HOST}:${RK3568_TARGET_DIR}/sensor_daemon ..."
scp -P "${RK3568_PORT}" -o "BindAddress=${RK3568_SSH_BIND}" \
    "${BIN}" "${RK3568_USER}@${RK3568_HOST}:${RK3568_TARGET_DIR}/sensor_daemon"

echo "[cross] remote ldd verification..."
ssh -p "${RK3568_PORT}" -b "${RK3568_SSH_BIND}" "${RK3568_USER}@${RK3568_HOST}" bash -s <<EOF
set -e
BIN="${RK3568_TARGET_DIR}/sensor_daemon"
chmod 755 "\${BIN}"
echo "=== file ==="
file "\${BIN}"
echo "=== ldd ==="
ldd "\${BIN}"
if ldd "\${BIN}" | grep -q 'not found'; then
    echo "ERROR: ldd reports missing libraries" >&2
    exit 1
fi
echo "=== ldd OK ==="
EOF

echo "[cross] deploy + ldd verification complete."
