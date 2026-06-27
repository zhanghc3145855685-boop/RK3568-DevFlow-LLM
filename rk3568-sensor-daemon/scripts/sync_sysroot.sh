#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYSROOT_DIR="${SYSROOT_DIR:-${ROOT_DIR}/sysroot}"
EXCLUDE_FILE="${ROOT_DIR}/scripts/sysroot.rsync-exclude"
MANIFEST="${ROOT_DIR}/docs/target-sysroot-manifest.md"

# --- board / network (Host-only direct link) ---
RK3568_HOST="${RK3568_HOST:-192.168.30.10}"
RK3568_USER="${RK3568_USER:-root}"
RK3568_PORT="${RK3568_PORT:-22}"
# VM IP on the Host-only NIC facing the board (ssh/rsync bind source)
RK3568_SSH_BIND="${RK3568_SSH_BIND:-192.168.30.128}"

RSYNC=(rsync -aHAX --numeric-ids --info=progress2 --delete)
SSH_BASE=(ssh -p "${RK3568_PORT}" -b "${RK3568_SSH_BIND}"
    -o ConnectTimeout=10
    -o StrictHostKeyChecking=accept-new)
RSYNC_SSH="${SSH_BASE[*]}"
REMOTE="${RK3568_USER}@${RK3568_HOST}"

usage() {
    cat <<EOF
Usage: $0 [--dry-run] [--no-manifest]

Sync KickPi sysroot libraries for cross-linking:
  ${REMOTE}:/lib/      -> ${SYSROOT_DIR}/lib/
  ${REMOTE}:/usr/lib/  -> ${SYSROOT_DIR}/usr/lib/

Environment:
  RK3568_HOST      Board IP (default 192.168.30.10)
  RK3568_SSH_BIND  VM bind IP on Host-only NIC (default 192.168.30.128)
  SYSROOT_DIR      Local sysroot path (default ./sysroot)

Requires: rsync, ssh
EOF
}

DRY_RUN=0
WRITE_MANIFEST=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) DRY_RUN=1; shift ;;
        --no-manifest) WRITE_MANIFEST=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    esac
done

for tool in rsync ssh; do
    if ! command -v "${tool}" >/dev/null 2>&1; then
        echo "[sync_sysroot] ERROR: missing command: ${tool}" >&2
        exit 1
    fi
done

if [[ ! -f "${EXCLUDE_FILE}" ]]; then
    echo "[sync_sysroot] ERROR: exclude file not found: ${EXCLUDE_FILE}" >&2
    exit 1
fi

echo "[sync_sysroot] target board:  ${REMOTE}"
echo "[sync_sysroot] ssh bind:      ${RK3568_SSH_BIND}"
echo "[sync_sysroot] local sysroot: ${SYSROOT_DIR}"

echo "[sync_sysroot] checking SSH connectivity..."
if ! "${SSH_BASE[@]}" "${REMOTE}" "echo ok" >/dev/null 2>&1; then
    echo "[sync_sysroot] ERROR: cannot reach ${REMOTE} via bind ${RK3568_SSH_BIND}" >&2
    echo "  Check Host-only cable, board IP, and: ping -I ${RK3568_SSH_BIND} ${RK3568_HOST}" >&2
    exit 1
fi

BOARD_FP="$("${SSH_BASE[@]}" "${REMOTE}" bash -s <<'EOF'
set -e
echo "uname=$(uname -m)"
if [ -f /etc/os-release ]; then
    . /etc/os-release
    echo "pretty=${PRETTY_NAME:-unknown}"
    echo "version_id=${VERSION_ID:-unknown}"
fi
if command -v ldd >/dev/null 2>&1; then
    ldd --version | head -1 | sed 's/^/ldd=/'
fi
if [ -f /lib/aarch64-linux-gnu/libc.so.6 ]; then
    echo "libc=/lib/aarch64-linux-gnu/libc.so.6"
elif [ -f /usr/lib/aarch64-linux-gnu/libc.so.6 ]; then
    echo "libc=/usr/lib/aarch64-linux-gnu/libc.so.6"
fi
EOF
)"

echo "[sync_sysroot] board fingerprint:"
echo "${BOARD_FP}" | sed 's/^/  /'

mkdir -p "${SYSROOT_DIR}/lib" "${SYSROOT_DIR}/usr/lib" "${SYSROOT_DIR}/usr/include"

RSYNC_ARGS=(-e "${RSYNC_SSH}" --exclude-from="${EXCLUDE_FILE}")
if [[ "${DRY_RUN}" -eq 1 ]]; then
    RSYNC_ARGS+=(--dry-run)
    echo "[sync_sysroot] DRY RUN — no local files will be changed"
fi

sync_one() {
    local remote_path="$1"
    local local_path="$2"
    echo "[sync_sysroot] rsync ${REMOTE}:${remote_path} -> ${local_path}"
    "${RSYNC[@]}" "${RSYNC_ARGS[@]}" \
        "${REMOTE}:${remote_path}" \
        "${local_path}"
}

sync_one "/lib/" "${SYSROOT_DIR}/lib/"
sync_one "/usr/lib/" "${SYSROOT_DIR}/usr/lib/"
sync_one "/usr/include/" "${SYSROOT_DIR}/usr/include/"

if [[ "${DRY_RUN}" -eq 1 ]]; then
    echo "[sync_sysroot] dry-run complete"
    exit 0
fi

verify_sysroot() {
    local ok=1
    local candidates=(
        "${SYSROOT_DIR}/lib/aarch64-linux-gnu/libc.so.6"
        "${SYSROOT_DIR}/usr/lib/aarch64-linux-gnu/libc.so.6"
        "${SYSROOT_DIR}/lib/libc.so.6"
    )
    local ld_candidates=(
        "${SYSROOT_DIR}/lib/ld-linux-aarch64.so.1"
        "${SYSROOT_DIR}/lib/aarch64-linux-gnu/ld-linux-aarch64.so.1"
    )

    for f in "${candidates[@]}"; do
        if [[ -f "${f}" ]]; then
            echo "[sync_sysroot] OK libc: ${f}"
            ok=0
            break
        fi
    done

    for f in "${ld_candidates[@]}"; do
        if [[ -f "${f}" || -L "${f}" ]]; then
            echo "[sync_sysroot] OK loader: ${f}"
            break
        fi
    done

    if [[ ! -f "${SYSROOT_DIR}/usr/include/linux/i2c-dev.h" ]]; then
        echo "[sync_sysroot] WARN: linux/i2c-dev.h missing (check /usr/include sync)" >&2
    else
        echo "[sync_sysroot] OK header: usr/include/linux/i2c-dev.h"
    fi

    if [[ "${ok}" -ne 0 ]]; then
        echo "[sync_sysroot] ERROR: libc.so.6 not found under ${SYSROOT_DIR}" >&2
        exit 1
    fi
}

verify_sysroot

if [[ "${WRITE_MANIFEST}" -eq 1 ]]; then
    mkdir -p "$(dirname "${MANIFEST}")"
    TS="$(date -Iseconds)"
    cat > "${MANIFEST}" <<EOF
# Target sysroot manifest (auto-generated)

- **Synced at:** ${TS}
- **Board:** ${REMOTE}
- **SSH bind:** ${RK3568_SSH_BIND}
- **Local sysroot:** ${SYSROOT_DIR}

## Board fingerprint

\`\`\`
${BOARD_FP}
\`\`\`

## Sync paths

| Remote | Local |
|--------|-------|
| \`/lib/\` | \`${SYSROOT_DIR}/lib/\` |
| \`/usr/lib/\` | \`${SYSROOT_DIR}/usr/lib/\` |
| \`/usr/include/\` | \`${SYSROOT_DIR}/usr/include/\` |

## Exclude file

\`${EXCLUDE_FILE}\`

## ldd not found remediation

If a library is missing at link time or on-board \`ldd\`:

1. On board: \`ldd /opt/sensor_daemon/sensor_daemon\`
2. Locate library: \`find /lib /usr/lib -name 'libXXX.so*'\`
3. Rsync single path, e.g.:
   \`\`\`bash
   rsync -aHAX -e "ssh -b ${RK3568_SSH_BIND}" \\
     ${REMOTE}:/usr/lib/aarch64-linux-gnu/libXXX.so.6 \\
     ${SYSROOT_DIR}/usr/lib/aarch64-linux-gnu/
   \`\`\`
4. Re-run Docker cross build and board ldd check.

## Notes

- Do **not** apt-install \`:arm64\` packages into Docker for missing libs.
- Re-run \`./scripts/sync_sysroot.sh\` after board OS/library updates.
EOF
    echo "[sync_sysroot] manifest written: ${MANIFEST}"
fi

echo "[sync_sysroot] done."
echo "  Next: stage 3 Docker build (COPY sysroot -> /usr/aarch64-linux-gnu)"
