# RK3568 aarch64 cross-compilation toolchain
# Usage: cmake -DCMAKE_TOOLCHAIN_FILE=cmake/toolchain-rk3568.cmake ..
#
# For KickPi board-rsync sysroot cross build, use:
#   ./scripts/sync_sysroot.sh
#   ./scripts/build_cross_docker.sh [--deploy]

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(RK3568_TOOLCHAIN_PREFIX "aarch64-linux-gnu" CACHE STRING "Cross compiler prefix")

set(CMAKE_C_COMPILER   ${RK3568_TOOLCHAIN_PREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${RK3568_TOOLCHAIN_PREFIX}-g++)

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
