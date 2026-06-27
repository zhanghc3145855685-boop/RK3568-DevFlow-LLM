#ifndef I2C_MPU6050_H
#define I2C_MPU6050_H

#include <stdint.h>

typedef struct {
    int16_t ax, ay, az;
    int16_t gx, gy, gz;
    float   temp_c;
} mpu6050_sample_t;

int  mpu6050_open(const char *i2c_dev, uint8_t addr);
void mpu6050_close(void);
int      mpu6050_init(void);
int      mpu6050_read(mpu6050_sample_t *out);
uint8_t  mpu6050_whoami(void);
const char *mpu6050_chip_name(void);
int      mpu6050_last_errno(void);

#endif
