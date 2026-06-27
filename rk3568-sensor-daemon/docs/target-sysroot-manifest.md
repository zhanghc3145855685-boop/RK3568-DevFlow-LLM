# Target sysroot manifest (auto-generated)

- **Synced at:** 2026-06-26T20:32:35+08:00
- **Board:** root@192.168.30.10
- **SSH bind:** 192.168.30.128
- **Local sysroot:** /home/zqw/project/rk3568-sensor-daemon/sysroot

## Board fingerprint

```
uname=aarch64
pretty=Ubuntu 20.04.6 LTS
version_id=20.04
ldd=ldd (Ubuntu GLIBC 2.31-0ubuntu9.9) 2.31
libc=/lib/aarch64-linux-gnu/libc.so.6
```

## Sync paths

| Remote | Local |
|--------|-------|
| `/lib/` | `/home/zqw/project/rk3568-sensor-daemon/sysroot/lib/` |
| `/usr/lib/` | `/home/zqw/project/rk3568-sensor-daemon/sysroot/usr/lib/` |
| `/usr/include/` | `/home/zqw/project/rk3568-sensor-daemon/sysroot/usr/include/` |

## Exclude file

`/home/zqw/project/rk3568-sensor-daemon/scripts/sysroot.rsync-exclude`

## ldd not found remediation

If a library is missing at link time or on-board `ldd`:

1. On board: `ldd /opt/sensor_daemon/sensor_daemon`
2. Locate library: `find /lib /usr/lib -name 'libXXX.so*'`
3. Rsync single path, e.g.:
   ```bash
   rsync -aHAX -e "ssh -b 192.168.30.128" \
     root@192.168.30.10:/usr/lib/aarch64-linux-gnu/libXXX.so.6 \
     /home/zqw/project/rk3568-sensor-daemon/sysroot/usr/lib/aarch64-linux-gnu/
   ```
4. Re-run Docker cross build and board ldd check.

## Notes

- Do **not** apt-install `:arm64` packages into Docker for missing libs.
- Re-run `./scripts/sync_sysroot.sh` after board OS/library updates.
