# KickPi RK3568 — board-rsync sysroot cross toolchain
# Use inside Docker: -DCMAKE_TOOLCHAIN_FILE=/src/cmake/toolchain-aarch64.cmake

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)

set(RK3568_TOOLCHAIN_PREFIX "aarch64-linux-gnu" CACHE STRING "Cross compiler prefix")
set(RK3568_CROSS_SYSROOT "/usr/aarch64-linux-gnu" CACHE PATH "Board-synced sysroot")

set(CMAKE_C_COMPILER   "/usr/bin/${RK3568_TOOLCHAIN_PREFIX}-gcc")
set(CMAKE_CXX_COMPILER "/usr/bin/${RK3568_TOOLCHAIN_PREFIX}-g++")
set(CMAKE_MAKE_PROGRAM "/usr/bin/make" CACHE FILEPATH "Make program")

if(NOT EXISTS "${CMAKE_C_COMPILER}")
    message(FATAL_ERROR "Cross compiler not found: ${CMAKE_C_COMPILER}")
endif()
if(NOT EXISTS "${CMAKE_MAKE_PROGRAM}")
    message(FATAL_ERROR "make not found: ${CMAKE_MAKE_PROGRAM}")
endif()

if(NOT EXISTS "${RK3568_CROSS_SYSROOT}")
    message(FATAL_ERROR "Sysroot not found: ${RK3568_CROSS_SYSROOT}")
endif()

set(CMAKE_SYSROOT "${RK3568_CROSS_SYSROOT}")
set(CMAKE_FIND_ROOT_PATH "${RK3568_CROSS_SYSROOT}")

set(CMAKE_C_FLAGS_INIT "--sysroot=${CMAKE_SYSROOT}")
set(CMAKE_CXX_FLAGS_INIT "--sysroot=${CMAKE_SYSROOT}")
set(CMAKE_EXE_LINKER_FLAGS_INIT "--sysroot=${CMAKE_SYSROOT}")

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
