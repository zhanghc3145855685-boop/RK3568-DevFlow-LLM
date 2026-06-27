cmake_minimum_required(VERSION 3.16)

add_executable(test_diag_log ../src/diag_log.c test_diag_log.c)
target_include_directories(test_diag_log PRIVATE ../include)
add_test(NAME diag_log COMMAND test_diag_log)

add_executable(test_config ../src/config.c test_config.c)
target_include_directories(test_config PRIVATE ../include)
add_test(NAME config COMMAND test_config)
