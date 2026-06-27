#include "config.h"
#include "diag_log.h"
#include "gpio_led.h"
#include "i2c_mpu6050.h"

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define SENSOR_DAEMON_BUILD_ID "1.0.3-burst-i2c"

static volatile sig_atomic_t g_running = 1;

static void on_signal(int sig)
{
    (void)sig;
    g_running = 0;
}

static void sleep_ms(int ms)
{
    struct timespec ts = {
        .tv_sec = ms / 1000,
        .tv_nsec = (long)(ms % 1000) * 1000000L,
    };
    nanosleep(&ts, NULL);
}

static int read_version_string(const char *path, char *buf, size_t len)
{
    FILE *fp = fopen(path, "r");
    if (!fp) {
        return -1;
    }
    if (!fgets(buf, (int)len, fp)) {
        fclose(fp);
        return -1;
    }
    fclose(fp);
    size_t n = strlen(buf);
    while (n > 0 && (buf[n - 1] == '\n' || buf[n - 1] == '\r')) {
        buf[--n] = '\0';
    }
    return 0;
}

static void print_status_line(const mpu6050_sample_t *s, int led_on)
{
    const char *fmt = isatty(STDOUT_FILENO)
        ? "\r[IMU] ax=%6d ay=%6d az=%6d | gx=%5d gy=%5d gz=%5d | T=%.1fC | LED=%s   "
        : "[IMU] ax=%6d ay=%6d az=%6d | gx=%5d gy=%5d gz=%5d | T=%.1fC | LED=%s\n";

    printf(fmt,
           s->ax, s->ay, s->az,
           s->gx, s->gy, s->gz,
           s->temp_c,
           led_on ? "ON " : "OFF");
    fflush(stdout);
}

int main(int argc, char **argv)
{
    sensor_config_t cfg;
    config_load_defaults(&cfg);

    int arg_rc = config_parse_args(&cfg, argc, argv);
    if (arg_rc != 0) {
        return arg_rc > 0 ? 0 : 1;
    }

    config_resolve_paths(&cfg, argv[0]);

    signal(SIGINT, on_signal);
    signal(SIGTERM, on_signal);

    if (diag_log_init(cfg.log_path) < 0) {
        fprintf(stderr, "Failed to open log: %s (%s)\n", cfg.log_path, strerror(errno));
        return 1;
    }

    char version_buf[256] = "unknown";
    read_version_string(cfg.version_path, version_buf, sizeof(version_buf));

    LOG_INFO("sensor_daemon starting (build %s)", SENSOR_DAEMON_BUILD_ID);
    LOG_INFO("version file: %s", version_buf);
    LOG_INFO("config: i2c=%s mpu_addr=0x%02x sample_hz=%d",
             cfg.i2c_dev ? cfg.i2c_dev : "simulate",
             cfg.mpu6050_addr, cfg.sample_hz);

    if (mpu6050_open(cfg.i2c_dev, cfg.mpu6050_addr) < 0) {
        LOG_ERROR("MPU6050 open failed on %s: %s", cfg.i2c_dev ? cfg.i2c_dev : "simulate",
                  strerror(errno));
        diag_log_close();
        return 1;
    }

    int init_rc = mpu6050_init();
    if (init_rc < 0) {
        if (init_rc == -2) {
            LOG_ERROR("IMU init failed: WHO_AM_I=0x%02x (expected 0x68 or 0x70)",
                      mpu6050_whoami());
        } else {
            LOG_ERROR("IMU init failed on %s: %s", cfg.i2c_dev, strerror(errno));
        }
        mpu6050_close();
        diag_log_close();
        return 1;
    }
    LOG_INFO("IMU ready: %s (addr=0x%02x, WHO_AM_I=0x%02x)",
             mpu6050_chip_name(), cfg.mpu6050_addr, mpu6050_whoami());

    if (gpio_led_init(0) < 0) {
        LOG_WARN("LED init failed on /sys/class/leds/work-led: %s (continuing without LED)",
                 strerror(errno));
        gpio_led_init(-1);
    } else {
        LOG_INFO("LED ready (/sys/class/leds/work-led)");
    }

    int sample_interval_ms = 1000 / cfg.sample_hz;
    int led_counter = 0;
    int led_on = 0;
    unsigned long sample_count = 0;
    unsigned long error_count = 0;

    printf("sensor_daemon running (Ctrl+C to stop)\n");

    while (g_running) {
        mpu6050_sample_t sample;
        if (mpu6050_read(&sample) < 0) {
            error_count++;
            LOG_WARN("MPU6050 read error (#%lu): %s", error_count, strerror(mpu6050_last_errno()));
            gpio_led_set(1);
            sleep_ms(sample_interval_ms);
            continue;
        }

        sample_count++;
        if (sample_count % (unsigned long)cfg.sample_hz == 0) {
            LOG_INFO("sample #%lu ax=%d ay=%d az=%d temp=%.1fC",
                     sample_count, sample.ax, sample.ay, sample.az, sample.temp_c);
        }

        led_counter += sample_interval_ms;
        if (led_counter >= cfg.led_blink_ms) {
            gpio_led_toggle();
            led_on = !led_on;
            led_counter = 0;
        }

        print_status_line(&sample, led_on);
        sleep_ms(sample_interval_ms);
    }

    printf("\n");
    LOG_INFO("sensor_daemon stopping (samples=%lu errors=%lu)", sample_count, error_count);

    gpio_led_close();
    mpu6050_close();
    diag_log_close();
    return 0;
}
