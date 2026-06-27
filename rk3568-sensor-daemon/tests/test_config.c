#include "config.h"

#include <stdio.h>
#include <string.h>

int main(void)
{
    sensor_config_t cfg;
    config_load_defaults(&cfg);

    if (strcmp(cfg.i2c_dev, "/dev/i2c-3") != 0 || cfg.mpu6050_addr != 0x68) {
        fprintf(stderr, "default config mismatch\n");
        return 1;
    }

    char *argv[] = {"sensor_daemon", "--simulate", "--sample-hz", "20", NULL};
    if (config_parse_args(&cfg, 4, argv) != 0) {
        fprintf(stderr, "config_parse_args failed\n");
        return 1;
    }

    if (cfg.i2c_dev != NULL || cfg.gpio_pin != -1 || cfg.sample_hz != 20) {
        fprintf(stderr, "parsed config mismatch\n");
        return 1;
    }

    return 0;
}
