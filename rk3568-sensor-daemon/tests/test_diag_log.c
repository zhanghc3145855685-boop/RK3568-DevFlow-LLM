#include "diag_log.h"

#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(void)
{
    const char *path = "/tmp/sensor_daemon_test_diag.log";
    unlink(path);

    if (diag_log_init(path) != 0) {
        fprintf(stderr, "diag_log_init failed\n");
        return 1;
    }

    LOG_INFO("test message %d", 42);
    diag_log_close();

    FILE *fp = fopen(path, "r");
    if (!fp) {
        fprintf(stderr, "log file not created\n");
        return 1;
    }

    char line[256];
    if (!fgets(line, sizeof(line), fp)) {
        fprintf(stderr, "log file empty\n");
        fclose(fp);
        return 1;
    }
    fclose(fp);

    if (!strstr(line, "[INFO]") || !strstr(line, "test message 42")) {
        fprintf(stderr, "unexpected log content: %s", line);
        return 1;
    }

    unlink(path);
    return 0;
}
