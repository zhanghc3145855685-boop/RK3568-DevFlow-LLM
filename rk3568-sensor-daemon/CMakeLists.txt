cmake_minimum_required(VERSION 3.16)
project(rk3568_sensor_daemon C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

option(BUILD_TESTS "Build host-side unit tests" ON)

set(SENSOR_DAEMON_SOURCES
    src/sensor_daemon.c
    src/i2c_mpu6050.c
    src/gpio_led.c
    src/diag_log.c
    src/config.c
)

add_executable(sensor_daemon ${SENSOR_DAEMON_SOURCES})
target_include_directories(sensor_daemon PRIVATE include)
target_link_libraries(sensor_daemon PRIVATE m)

install(TARGETS sensor_daemon RUNTIME DESTINATION bin)
install(FILES version.json DESTINATION .)

if(BUILD_TESTS)
    enable_testing()
    add_subdirectory(tests)
endif()
