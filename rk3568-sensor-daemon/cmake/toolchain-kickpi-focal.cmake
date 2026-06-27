# KickPi Ubuntu 20.04 (focal) aarch64 cross toolchain
# Use inside docker/Dockerfile.focal-cross (ubuntu:20.04 + gcc-aarch64-linux-gnu)
# Target glibc: 2.31 (matches KickPi fingerprint)

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(RK3568_TOOLCHAIN_PREFIX "aarch64-linux-gnu" CACHE STRING "Cross compiler prefix")
set(RK3568_CROSS_SYSROOT "/usr/aarch64-linux-gnu" CACHE PATH "Focal arm64 cross sysroot")

set(CMAKE_C_COMPILER   ${RK3568_TOOLCHAIN_PREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${RK3568_TOOLCHAIN_PREFIX}-g++)

if(EXISTS "${RK3568_CROSS_SYSROOT}/lib")
    set(CMAKE_SYSROOT "${RK3568_CROSS_SYSROOT}")
    set(CMAKE_FIND_ROOT_PATH "${RK3568_CROSS_SYSROOT}")
endif()

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
