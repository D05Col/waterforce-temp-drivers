# waterforce-tempd

Makes the fan profiles of a Gigabyte AORUS WATERFORCE X AIO (USB `1044:7a4d`) actually
follow your CPU temperature on Linux.

The cooler's built-in profiles (Quiet, Balance, Performance, ...) are curves over a CPU
temperature that the **host** has to send over USB. On Windows, GIGABYTE Control Center does
this. Without it, the firmware keeps using the last value it got, so the fan sits at one fixed
duty. This small daemon (standard-library Python) reads the CPU temperature (`k10temp` Tctl/Tdie,
`zenpower`, or Intel `coretemp` package) and sends it every 1.5 s.

## Install

You need write access to the cooler's hidraw node. See the udev rule below.

```bash
ln -s "$PWD/waterforce-tempd" ~/.local/bin/waterforce-tempd
ln -s "$PWD/waterforce-tempd.service" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now waterforce-tempd
```

udev rule (`/etc/udev/rules.d/70-waterforce.rules`, must sort before `73-seat-late.rules`):

```
SUBSYSTEM=="hidraw", ATTRS{idVendor}=="1044", ATTRS{idProduct}=="7a4d", TAG+="uaccess"
```

Pick the profile itself with `aorus-fan set <profile>` (the omarchy plugin) or any tool that
sends the `0xE5` + `0xB6` commands.

## Protocol

All output reports are report ID `0x99`, 6144 bytes, written to `/dev/hidrawN`.

| Command | Bytes | Meaning |
|---|---|---|
| `0xE0` | `99 E0 00 <cpu °C> …` | Host CPU temperature that the fan curve uses. GCC sends it every ~1.6 s. |
| `0xCD` | `99 CD …` | RGB / lighting (seen during a colour fade in the capture). |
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
