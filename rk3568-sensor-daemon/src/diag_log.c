#include "diag_log.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static FILE *g_log = NULL;

int diag_log_init(const char *path)
{
    g_log = fopen(path, "a");
    if (!g_log) {
        return -1;
    }
    return 0;
}

void diag_log_close(void)
{
    if (g_log) {
        fclose(g_log);
        g_log = NULL;
    }
}

void diag_log_vwrite(const char *level, const char *fmt, va_list ap)
{
    if (!g_log) {
        return;
    }

    struct timespec ts;
    clock_gettime(CLOCK_REALTIME, &ts);
    struct tm tm;
    localtime_r(&ts.tv_sec, &tm);

    char ts_buf[32];
    strftime(ts_buf, sizeof(ts_buf), "%Y-%m-%d %H:%M:%S", &tm);

    va_list ap_copy;
    va_copy(ap_copy, ap);

    fprintf(g_log, "[%s.%03ld] [%s] ", ts_buf, ts.tv_nsec / 1000000L, level);
    vfprintf(g_log, fmt, ap);
    fputc('\n', g_log);
    fflush(g_log);

    fprintf(stderr, "[%s] ", level);
    vfprintf(stderr, fmt, ap_copy);
    va_end(ap_copy);
    fputc('\n', stderr);
    fflush(stderr);
}

void diag_log_write(const char *level, const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    diag_log_vwrite(level, fmt, ap);
    va_end(ap);
}
