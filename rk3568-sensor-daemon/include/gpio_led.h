#ifndef GPIO_LED_H
#define GPIO_LED_H

int  gpio_led_init(int pin);
void gpio_led_close(void);
int  gpio_led_set(int on);
int  gpio_led_toggle(void);

#endif
