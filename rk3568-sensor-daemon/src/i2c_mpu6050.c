#include "i2c_mpu6050.h"

#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#include <linux/i2c-dev.h>
#include <linux/i2c.h>

#define MPU6050_REG_PWR_MGMT_1   0x6B
#define MPU6050_REG_WHO_AM_I     0x75
#define MPU6050_REG_ACCEL_XOUT_H 0x3B
#define MPU6050_WHO_AM_I_EXPECT  0x68
#define MPU6050_WHO_AM_I_ALT     0x70

static int g_fd = -1;
static uint8_t g_addr = 0x68;
static uint8_t g_whoami = 0;
static int g_last_errno = 0;
static int g_simulate = 0;
static unsigned g_sim_tick = 0;

static void i2c_note_error(void)
{
    g_last_errno = errno;
}

static int mpu6050_whoami_ok(uint8_t who)
{
    return who == MPU6050_WHO_AM_I_EXPECT || who == MPU6050_WHO_AM_I_ALT;
}

static int i2c_smbus_write_byte_data(uint8_t reg, uint8_t val)
{
    union i2c_smbus_data data;
    struct i2c_smbus_ioctl_data args = {
        .read_write = I2C_SMBUS_WRITE,
        .command    = reg,
        .size       = I2C_SMBUS_BYTE_DATA,
        .data       = &data,
    };

    data.byte = val;
    if (ioctl(g_fd, I2C_SMBUS, &args) < 0) {
        i2c_note_error();
        return -1;
    }
    return 0;
}

static int i2c_smbus_read_byte_data(uint8_t reg, uint8_t *val)
{
    union i2c_smbus_data data;
    struct i2c_smbus_ioctl_data args = {
        .read_write = I2C_SMBUS_READ,
        .command    = reg,
        .size       = I2C_SMBUS_BYTE_DATA,
        .data       = &data,
    };

    if (ioctl(g_fd, I2C_SMBUS, &args) < 0) {
        i2c_note_error();
        return -1;
    }
    *val = data.byte;
    return 0;
}

static int i2c_rdwr_read_bytes(uint8_t reg, uint8_t *data, size_t len)
{
    struct i2c_msg msgs[2];
    struct i2c_rdwr_ioctl_data xfer = {
        .msgs  = msgs,
        .nmsgs = 2,
    };

    msgs[0].addr  = g_addr;
    msgs[0].flags = 0;
    msgs[0].len   = 1;
    msgs[0].buf   = &reg;

    msgs[1].addr  = g_addr;
    msgs[1].flags = I2C_M_RD;
    msgs[1].len   = (uint16_t)len;
    msgs[1].buf   = data;

    if (ioctl(g_fd, I2C_RDWR, &xfer) < 0) {
        i2c_note_error();
        return -1;
    }
    return 0;
}

static int i2c_read_bytes_sequential(uint8_t reg, uint8_t *data, size_t len)
{
    for (size_t i = 0; i < len; ++i) {
        if (i2c_smbus_read_byte_data((uint8_t)(reg + i), &data[i]) < 0) {
            return -1;
        }
    }
    return 0;
}

static int i2c_read_bytes(uint8_t reg, uint8_t *data, size_t len)
{
    if (len == 1) {
        return i2c_smbus_read_byte_data(reg, data);
    }
    if (i2c_rdwr_read_bytes(reg, data, len) == 0) {
        return 0;
    }
    return i2c_read_bytes_sequential(reg, data, len);
}

static int i2c_write_byte(uint8_t reg, uint8_t val)
{
    return i2c_smbus_write_byte_data(reg, val);
}

int mpu6050_open(const char *i2c_dev, uint8_t addr)
{
    if (!i2c_dev) {
        g_simulate = 1;
        g_addr = addr;
        return 0;
    }

    g_fd = open(i2c_dev, O_RDWR);
    if (g_fd < 0) {
        return -1;
    }

    if (ioctl(g_fd, I2C_SLAVE, addr) < 0) {
        close(g_fd);
        g_fd = -1;
        return -1;
    }

    g_addr = addr;
    g_simulate = 0;
    return 0;
}

void mpu6050_close(void)
{
    if (g_fd >= 0) {
        close(g_fd);
        g_fd = -1;
    }
}

int mpu6050_init(void)
{
    if (g_simulate) {
        return 0;
    }

    g_whoami = 0;
    if (i2c_read_bytes(MPU6050_REG_WHO_AM_I, &g_whoami, 1) < 0) {
        return -1;
    }
    if (!mpu6050_whoami_ok(g_whoami)) {
        return -2;
    }

    if (i2c_write_byte(MPU6050_REG_PWR_MGMT_1, 0x00) < 0) {
        return -1;
    }

    return 0;
}

uint8_t mpu6050_whoami(void)
{
    return g_whoami;
}

const char *mpu6050_chip_name(void)
{
    if (mpu6050_whoami_ok(g_whoami)) {
        return "MPU6050";
    }
    return "unknown";
}

int mpu6050_read(mpu6050_sample_t *out)
{
    if (!out) {
        return -1;
    }

    if (g_simulate) {
        double t = g_sim_tick * 0.1;
        out->ax = (int16_t)(1000.0 * sin(t));
        out->ay = (int16_t)(1000.0 * cos(t));
        out->az = 16384;
        out->gx = (int16_t)(100.0 * sin(t * 0.5));
        out->gy = (int16_t)(100.0 * cos(t * 0.5));
        out->gz = 0;
        out->temp_c = 25.0f + (float)(g_sim_tick % 10) * 0.1f;
        g_sim_tick++;
        return 0;
    }

    uint8_t raw[14];
    if (i2c_read_bytes(MPU6050_REG_ACCEL_XOUT_H, raw, 14) < 0) {
        return -1;
    }

    out->ax = (int16_t)((raw[0] << 8) | raw[1]);
    out->ay = (int16_t)((raw[2] << 8) | raw[3]);
    out->az = (int16_t)((raw[4] << 8) | raw[5]);
    out->gx = (int16_t)((raw[8] << 8) | raw[9]);
    out->gy = (int16_t)((raw[10] << 8) | raw[11]);
    out->gz = (int16_t)((raw[12] << 8) | raw[13]);

    int16_t temp_raw = (int16_t)((raw[6] << 8) | raw[7]);
    out->temp_c = (float)temp_raw / 340.0f + 36.53f;

    return 0;
}

int mpu6050_last_errno(void)
{
    return g_last_errno;
}
