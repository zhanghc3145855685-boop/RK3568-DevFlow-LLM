#ifndef CONFIG_H
#define CONFIG_H

#include <stdint.h>

typedef struct {
    const char *i2c_dev;
    uint8_t     mpu6050_addr;
    int         gpio_pin;
    const char *log_path;
    const char *version_path;
    int         sample_hz;
    int         led_blink_ms;
} sensor_config_t;

void config_load_defaults(sensor_config_t *cfg);
int  config_parse_args(sensor_config_t *cfg, int argc, char **argv);
void config_resolve_paths(sensor_config_t *cfg, const char *argv0);

#endif
