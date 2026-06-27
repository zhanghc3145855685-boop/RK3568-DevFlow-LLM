# =============================================================================
# KickPi RK3568 — Final cross-build image (stage 1 toolchain + board sysroot)
#
# Prerequisite (on VM, before docker build):
#   ./scripts/sync_sysroot.sh
#
# Build:
#   docker build -f docker/Dockerfile -t rk3568-cross:latest .
#
# Rules:
#   - NO dpkg --add-architecture arm64
#   - NO apt :arm64 runtime libraries
#   - Sysroot ONLY from COPY ./sysroot (rsync from board)
# =============================================================================

# ---------- stage 1: x86 cross toolchain (ubuntu 20.04 / focal) ----------
FROM ubuntu:20.04 AS toolchain

ARG DEBIAN_FRONTEND=noninteractive
ARG APT_MIRROR=mirrors.aliyun.com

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

RUN set -eux; \
    check_mirror() { timeout 8 bash -c "cat < /dev/null > /dev/tcp/${APT_MIRROR}/80"; }; \
    apt_update_ok() { apt-get update -o Acquire::Retries=3 -o Acquire::http::Timeout=30; }; \
    n=1; \
    while [ "${n}" -le 5 ]; do \
        echo "[toolchain] network check ${n}/5 -> ${APT_MIRROR}"; \
        if check_mirror && apt_update_ok; then break; fi; \
        if [ "${n}" -eq 5 ]; then echo "[toolchain] ERROR: apt update failed" >&2; exit 1; fi; \
        n=$((n + 1)); sleep 5; \
    done; \
    apt-get install -y --no-install-recommends \
        ca-certificates make cmake \
        gcc-aarch64-linux-gnu g++-aarch64-linux-gnu binutils-aarch64-linux-gnu \
    && rm -rf /var/lib/apt/lists/*; \
    aarch64-linux-gnu-gcc --version | head -1

# ---------- stage 2: inject board sysroot ----------
FROM toolchain

ENV RK3568_TOOLCHAIN_PREFIX=aarch64-linux-gnu
ENV CMAKE_SYSROOT=/usr/aarch64-linux-gnu

COPY ./sysroot /usr/aarch64-linux-gnu

RUN set -eux; \
    test -d "${CMAKE_SYSROOT}/lib"; \
    test -d "${CMAKE_SYSROOT}/usr/lib"; \
    ( test -f "${CMAKE_SYSROOT}/lib/aarch64-linux-gnu/libc.so.6" \
      || test -f "${CMAKE_SYSROOT}/usr/lib/aarch64-linux-gnu/libc.so.6" ); \
    command -v make; \
    command -v cmake; \
    command -v aarch64-linux-gnu-gcc; \
    echo "[sysroot] board libraries present under ${CMAKE_SYSROOT}"

WORKDIR /src
CMD ["bash"]
