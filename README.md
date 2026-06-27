# rk3568-sensor-daemon

KickPi **RK3568** 平台上的 Linux 传感器采集中间件：周期性读取 **MPU6050**（I2C），通过内核 **work-led** 指示状态，支持结构化诊断日志、Docker 交叉编译与 systemd 自启动。

> **开发说明：** 本项目在开发过程中使用 [Cursor](https://cursor.com) IDE 及其内置 **LLM 辅助编程**（代码生成、联调排查、Shell/CMake/Dockerfile 编写等）。业务逻辑与板端验证均由开发者完成并人工复核。

**当前版本：** `1.0.3` · **Build ID：** `1.0.3-burst-i2c`

---

## 功能特性

- **IMU 采集：** `/dev/i2c-3` + MPU6050（WHO_AM_I 支持 `0x68` / `0x70`）
- **状态 LED：** `/sys/class/leds/work-led`（不占用用户态 GPIO export）
- **诊断日志：** `diag.log` + 终端 stderr 双通道输出
- **版本标识：** `version.json`
- **部署方式：**
  - **推荐：** Docker 交叉编译 + 板端 sysroot 对齐（glibc 2.31）
  - **备选：** 板端 native 编译（`deploy.sh`）
- **自启动：** systemd 服务（见下文）
- **OTA：** 🚧 **施工中**（见 [OTA（施工中）](#ota施工中)）

---

## 硬件与环境

| 项目 | 说明 |
|------|------|
| 开发板 | KickPi RK3568（Ubuntu 20.04.6 / glibc **2.31** / kernel 5.10） |
| 传感器 | MPU6050 @ I2C 地址 `0x68`，总线 **I2C3_m0** → `/dev/i2c-3` |
| 状态灯 | 内核节点 `/sys/class/leds/work-led` |
| 编译机 | x86_64 虚拟机（Host-only 直连） |
| 默认网络 | 板 `192.168.30.10` · VM `192.168.30.128` |

---

## 仓库结构

```text
rk3568-sensor-daemon/
├── src/                          # sensor_daemon 源码
├── include/
├── cmake/
│   └── toolchain-aarch64.cmake   # 板端 sysroot 交叉工具链
├── docker/
│   └── Dockerfile                # focal 工具链 + COPY sysroot
├── scripts/
│   ├── sync_sysroot.sh           # 从板端 rsync lib/include
│   ├── build_cross_docker.sh     # Docker 交叉编译 + 可选 deploy
│   ├── deploy.sh                 # 板端 native 编译部署
│   ├── ota_pack.sh               # 🚧 施工中
│   └── ota_apply.sh              # 🚧 施工中
├── docs/
│   └── target-sysroot-manifest.md
├── version.json
└── sysroot/                      # 本地生成，不提交 Git（见 .gitignore）
```

---

## 快速开始

### 前置依赖

**虚拟机：**

- `docker` · `cmake` · `rsync` · `ssh` / `scp`
- 与板卡 Host-only 网络互通

**开发板：**

- SSH 可登录（默认 `root@192.168.30.10`）
- `i2cdetect` 可看到 `0x68`（可选，用于联调）

---

### 方式一：Docker 交叉编译（推荐）

与 KickPi **glibc 2.31** 对齐，适合可复现交付。

```bash
# 1. 同步板端 sysroot（首次或固件升级后）
./scripts/sync_sysroot.sh

# 2. 交叉编译
./scripts/build_cross_docker.sh

# 3. 编译 + 上板 + ldd 验证
./scripts/build_cross_docker.sh --deploy
```

**产物：** `build-aarch64-cross/sensor_daemon`

**手动运行：**

```bash
ssh -b 192.168.30.128 root@192.168.30.10 \
  "/opt/sensor_daemon/sensor_daemon"
```

---

### 方式二：板端 native 编译

适合快速迭代，依赖板载 `gcc` / `cmake`：

```bash
./scripts/deploy.sh
```

---

## systemd 自启动

部署完成后在板端执行：

```bash
cp /opt/sensor_daemon/sensor_daemon.service.example \
   /etc/systemd/system/sensor_daemon.service

systemctl daemon-reload
systemctl enable --now sensor_daemon
systemctl status sensor_daemon
```

**查看日志：**

```bash
journalctl -u sensor_daemon -f
cat /opt/sensor_daemon/diag.log
```

---

## 运行参数

```text
/opt/sensor_daemon/sensor_daemon [options]

  --i2c-dev PATH       I2C 设备（默认 /dev/i2c-3）
  --mpu-addr HEX       MPU6050 地址（默认 0x68）
  --log PATH           日志文件（默认 <安装目录>/diag.log）
  --sample-hz N        采样率 Hz（默认 10）
  --simulate           跳过硬件，输出模拟数据
  -h, --help           帮助
```

---

## 主机单元测试

```bash
./scripts/run_tests.sh
```

---

## OTA（施工中）

> 🚧 **本模块尚未完成，API 与流程可能变更，请勿用于生产环境。**

仓库中已预留脚本骨架，计划支持：

- [ ] `ota_pack.sh` — 打包 `sensor_daemon` + `version.json`
- [ ] `ota_apply.sh` — 板端解压、备份旧二进制、安装新版本
- [ ] 自动回滚脚本
- [ ] 与 `build_cross_docker.sh` 产物路径统一
- [ ] 升级/回滚联调 checklist

当前请使用 **`build_cross_docker.sh --deploy`** 或 **`deploy.sh`** 进行部署。

---

## 重新烧录固件后

板端 `/opt/sensor_daemon` 与 systemd 配置会丢失，虚拟机侧工具链与脚本**不受影响**。

```bash
# 若新固件与旧版 glibc/库一致，可跳过 sync
./scripts/sync_sysroot.sh

./scripts/build_cross_docker.sh --deploy

# 板端重新 enable systemd（见上文）
```

---

## 常见问题

| 现象 | 处理 |
|------|------|
| `GLIBC_2.34 not found` | 勿用 Ubuntu 22.04 宿主机交叉编译；用 Docker focal 或板端 native |
| IMU init WHO_AM_I 失败 | 板端 `i2cget -y 3 0x68 0x75`；0x70 已支持 |
| 持续 read error | 检查 `/dev/i2c-3` 权限与 I2C3_m0 接线 |
| LED 无反应 | `echo 1 > /sys/class/leds/work-led/brightness` |
| CMake 容器内报错 | 使用 `build_cross_docker.sh`（容器内 `/src` 路径） |

---

## 开发工具链说明（Cursor + LLM）

本项目使用 **[Cursor](https://cursor.com)** 作为 IDE，并在以下环节借助 **LLM** 辅助：

- 交叉编译 Docker / sysroot / CMake 工具链搭建
- I2C、GLIBC、部署脚本等联调问题排查
- README、联调文档与脚本注释整理

**所有板端运行结果、硬件接线与最终代码均经人工验证。** LLM 输出不作为未经测试的交付物。

---
