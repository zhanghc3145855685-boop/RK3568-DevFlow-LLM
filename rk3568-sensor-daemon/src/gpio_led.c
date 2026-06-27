#include "gpio_led.h"

#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#define LED_BRIGHTNESS_PATH "/sys/class/leds/work-led/brightness"

static int g_simulate = 0;
static int g_state = 0;

static int write_sysfs(const char *path, const char *value)
{
    int fd = open(path, O_WRONLY);
    if (fd < 0) {
        return -1;
    }
    ssize_t n = write(fd, value, strlen(value));
    close(fd);
    return (n == (ssize_t)strlen(value)) ? 0 : -1;
}

int gpio_led_init(int pin)
{
    (void)pin;

    if (pin < 0) {
        g_simulate = 1;
        return 0;
    }

    if (access(LED_BRIGHTNESS_PATH, W_OK) != 0) {
        return -1;
    }

    g_simulate = 0;
    return gpio_led_set(0);
}

void gpio_led_close(void)
{
    if (g_simulate) {
        return;
    }

    gpio_led_set(0);
}

int gpio_led_set(int on)
{
    g_state = on ? 1 : 0;

    if (g_simulate) {
        return 0;
    }

    return write_sysfs(LED_BRIGHTNESS_PATH, on ? "1" : "0");
}

int gpio_led_toggle(void)
{
    return gpio_led_set(!g_state);
}
