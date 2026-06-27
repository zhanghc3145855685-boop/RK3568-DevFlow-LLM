#ifndef DIAG_LOG_H
#define DIAG_LOG_H

#include <stdarg.h>

int  diag_log_init(const char *path);
void diag_log_close(void);
void diag_log_write(const char *level, const char *fmt, ...);
void diag_log_vwrite(const char *level, const char *fmt, va_list ap);

#define LOG_INFO(fmt, ...)  diag_log_write("INFO", fmt, ##__VA_ARGS__)
#define LOG_WARN(fmt, ...)  diag_log_write("WARN", fmt, ##__VA_ARGS__)
#define LOG_ERROR(fmt, ...) diag_log_write("ERROR", fmt, ##__VA_ARGS__)

#endif
