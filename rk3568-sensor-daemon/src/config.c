#include "config.h"

#include <libgen.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static char g_log_path[PATH_MAX];
static char g_version_path[PATH_MAX];

void config_load_defaults(sensor_config_t *cfg)
{
    cfg->i2c_dev       = "/dev/i2c-3";
    cfg->mpu6050_addr  = 0x68;
    cfg->gpio_pin      = -1;
    cfg->log_path      = "diag.log";
    cfg->version_path  = "version.json";
    cfg->sample_hz     = 10;
    cfg->led_blink_ms  = 500;
}

static void print_usage(const char *prog)
{
    fprintf(stderr,
            "Usage: %s [options]\n"
            "  --i2c-dev PATH       I2C device (default /dev/i2c-3)\n"
            "  --mpu-addr HEX       MPU6050 I2C address (default 0x68)\n"
            "  --gpio-pin N         Ignored (legacy option)\n"
            "  --log PATH           Diagnostic log file (default <exe-dir>/diag.log)\n"
            "  --version PATH       Version json path (default <exe-dir>/version.json)\n"
            "  --sample-hz N        Sample rate in Hz (default 10)\n"
            "  --led-blink-ms N     LED blink interval ms (default 500)\n"
            "  --simulate           Skip hardware, generate fake IMU data\n"
            "  -h, --help           Show this help\n",
            prog);
}

int config_parse_args(sensor_config_t *cfg, int argc, char **argv)
{
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "-h") == 0 || strcmp(argv[i], "--help") == 0) {
            print_usage(argv[0]);
            return 1;
        }
        if (strcmp(argv[i], "--i2c-dev") == 0 && i + 1 < argc) {
            cfg->i2c_dev = argv[++i];
        } else if (strcmp(argv[i], "--mpu-addr") == 0 && i + 1 < argc) {
            cfg->mpu6050_addr = (uint8_t)strtol(argv[++i], NULL, 0);
        } else if (strcmp(argv[i], "--gpio-pin") == 0 && i + 1 < argc) {
            cfg->gpio_pin = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--log") == 0 && i + 1 < argc) {
            cfg->log_path = argv[++i];
        } else if (strcmp(argv[i], "--version") == 0 && i + 1 < argc) {
            cfg->version_path = argv[++i];
        } else if (strcmp(argv[i], "--sample-hz") == 0 && i + 1 < argc) {
            cfg->sample_hz = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--led-blink-ms") == 0 && i + 1 < argc) {
            cfg->led_blink_ms = atoi(argv[++i]);
        } else if (strcmp(argv[i], "--simulate") == 0) {
            cfg->i2c_dev = NULL;
            cfg->gpio_pin = -1;
        } else {
            fprintf(stderr, "Unknown option: %s\n", argv[i]);
            print_usage(argv[0]);
            return -1;
        }
    }

    if (cfg->sample_hz <= 0) {
        cfg->sample_hz = 10;
    }
    if (cfg->led_blink_ms <= 0) {
        cfg->led_blink_ms = 500;
    }
    return 0;
}

static int path_join_dir_file(const char *dir, const char *file, char *out, size_t out_len)
{
    if (snprintf(out, out_len, "%s/%s", dir, file) >= (int)out_len) {
        return -1;
    }
    return 0;
}

static int resolve_path_from_exe(const char *argv0, const char *rel, char *out, size_t out_len)
{
    char exe_path[PATH_MAX];
    ssize_t n = readlink("/proc/self/exe", exe_path, sizeof(exe_path) - 1);
    if (n < 0) {
        if (argv0[0] == '\0' || realpath(argv0, exe_path) == NULL) {
            return path_join_dir_file(".", rel, out, out_len);
        }
    } else {
        exe_path[n] = '\0';
    }

    char dir_path[PATH_MAX];
    snprintf(dir_path, sizeof(dir_path), "%s", exe_path);
    char *dir = dirname(dir_path);
    return path_join_dir_file(dir, rel, out, out_len);
}

void config_resolve_paths(sensor_config_t *cfg, const char *argv0)
{
    if (cfg->log_path[0] != '/') {
        if (resolve_path_from_exe(argv0, cfg->log_path, g_log_path, sizeof(g_log_path)) == 0) {
            cfg->log_path = g_log_path;
        }
    }

    if (cfg->version_path[0] != '/') {
        if (resolve_path_from_exe(argv0, cfg->version_path, g_version_path, sizeof(g_version_path)) == 0) {
            cfg->version_path = g_version_path;
        }
    }
}
