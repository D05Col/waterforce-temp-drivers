# waterforce-tempd

Makes the fan profiles of a Gigabyte AORUS WATERFORCE X AIO (USB `1044:7a4d`) actually
follow your CPU temperature on Linux.

The cooler's built-in profiles (Quiet, Balance, Performance, ...) are curves over a CPU
temperature that the **host** has to send over USB. On Windows, GIGABYTE Control Center does
this. Without it, the firmware keeps using the last value it got, so the fan sits at one fixed
duty. This small daemon (standard-library Python) reads the CPU temperature (`k10temp` Tctl/Tdie,
`zenpower`, or Intel `coretemp` package) and sends it every 1.5 s.

## Install

```bash
./install.sh
```

This asks for sudo, copies the script to `/usr/local/bin` and installs a systemd **system**
service that starts at boot, before anyone logs in, and restarts if it dies. Run it again to
update. It runs as root only so it can open the hidraw node. The unit drops every capability
and only allows hidraw devices, no network and no writes to the filesystem.

Check it with `systemctl status waterforce-tempd`. To remove it:

```bash
sudo systemctl disable --now waterforce-tempd
sudo rm /usr/local/bin/waterforce-tempd /etc/systemd/system/waterforce-tempd.service
```

It is a userspace daemon writing raw HID reports through `/dev/hidraw`, not a kernel driver.
The in-kernel `gigabyte_waterforce` hwmon driver keeps working alongside it for read-only
telemetry.

Pick the profile itself with `aorus-fan set <profile>` (the omarchy plugin) or any tool that
sends the `0xE5` + `0xB6` commands.

## Protocol

All output reports are report ID `0x99`, 6144 bytes, written to `/dev/hidrawN`.

| Command | Bytes | Meaning |
|---|---|---|
| `0xE0` | `99 E0 00 <cpu °C> …` | Host CPU temperature that the fan curve uses. GCC sends it every ~1.6 s. |
| `0xCD` | `99 CD <R> <G> <B>` | Set the LED colour. GCC animates effects (breathing) by streaming these about every 80 ms. |
| `0xE5` | `99 E5 01 <fan>` / `99 E5 02 <pump>` | Select a built-in profile. |
| `0xB6` | `99 B6` | Commit the profile. |
| `0xDA` | `99 DA` | Status query (RPM, duty, coolant). |

GCC also fills `0xE0` bytes 4..11 (for example `10 04 08 08 2d 00 0a 20`). These look like
stats for the LCD (clock, load, GPU?) and the fan curve ignores them. Only byte 3 is sent here.

Tested on an X360 with the Quiet profile: a fake 30 °C gives 32% duty, real ~40 °C gives
44%, 85 °C (and an all-core load at ~80 °C) gives 100%. The fixed duty without the daemon was 56%.

**The firmware has no timeout.** It holds the last temperature until a new one arrives. If the
daemon stops while the CPU is cool, the fan stays slow under load. The systemd unit uses
`Restart=always` for this reason.

The LCD also shows the byte-3 temperature.
