# =============================================================================
# Stage 1 — Cross toolchain only (host-side packages, NO arm64 runtime libs)
# Target board: KickPi RK3568, Ubuntu 20.04 / glibc 2.31 (192.168.30.10)
# Build host:   x86_64 VM 192.168.30.128
# Pipeline:     stage1 (this) → sync_sysroot.sh → final Dockerfile COPY sysroot
# =============================================================================
#
# Usage (build toolchain layer image):
#   docker build -f docker/stage1-toolchain.Dockerfile -t rk3568-toolchain:stage1 .
#
# Do NOT install:
#   - dpkg --add-architecture arm64
#   - libc6:arm64 / any :arm64 runtime packages
#   - libc6-dev-arm64-cross (sysroot comes from board rsync, stage 3)

FROM ubuntu:20.04

ARG DEBIAN_FRONTEND=noninteractive
ARG APT_MIRROR=mirrors.aliyun.com

# --- 1) Replace default Ubuntu sources with Aliyun mirror (before apt update) ---
RUN set -eux; \
    if [ -f /etc/apt/sources.list ]; then \
        sed -i \
            -e "s|http://archive.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|http://security.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|https://archive.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|https://security.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            /etc/apt/sources.list; \
    fi; \
    find /etc/apt/sources.list.d -type f -name '*.list' -print0 2>/dev/null \
        | xargs -0r sed -i \
            -e "s|http://archive.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|http://security.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|https://archive.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g" \
            -e "s|https://security.ubuntu.com/ubuntu|http://${APT_MIRROR}/ubuntu|g"

# --- 2) Network check + apt update (retry) ---
RUN set -eux; \
    check_mirror() { timeout 8 bash -c "cat < /dev/null > /dev/tcp/${APT_MIRROR}/80"; }; \
    apt_update_ok() { apt-get update -o Acquire::Retries=3 -o Acquire::http::Timeout=30; }; \
    n=1; \
    while [ "${n}" -le 5 ]; do \
        echo "[stage1] network check ${n}/5 -> ${APT_MIRROR}"; \
        if check_mirror && apt_update_ok; then \
            echo "[stage1] apt source ready"; \
            break; \
        fi; \
        if [ "${n}" -eq 5 ]; then \
            echo "[stage1] ERROR: mirror unreachable or apt update failed" >&2; \
            exit 1; \
        fi; \
        n=$((n + 1)); \
        sleep 5; \
    done

# --- 3) Cross compiler toolchain ONLY (x86-hosted, links against board sysroot later) ---
RUN set -eux; \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        make \
        cmake \
        gcc-aarch64-linux-gnu \
        g++-aarch64-linux-gnu \
        binutils-aarch64-linux-gnu \
    && rm -rf /var/lib/apt/lists/*

# --- 4) Sanity check ---
RUN set -eux; \
    aarch64-linux-gnu-gcc --version | head -1; \
    aarch64-linux-gnu-g++ --version | head -1; \
    test -x /usr/bin/aarch64-linux-gnu-gcc; \
    test -x /usr/bin/aarch64-linux-gnu-g++

ENV RK3568_TOOLCHAIN_PREFIX=aarch64-linux-gnu
WORKDIR /src

# Stage 2/3 will mount or COPY ./sysroot and set CMAKE_SYSROOT
CMD ["aarch64-linux-gnu-gcc", "--version"]
