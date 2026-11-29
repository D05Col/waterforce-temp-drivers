# waterforce-tempd

Makes the fan profiles of a Gigabyte AORUS WATERFORCE X AIO cooler follow your CPU
temperature on Linux.

The cooler's built-in profiles (Quiet, Balance, Performance, ...) are curves over a CPU
temperature that the **host** has to send over USB. On Windows, GIGABYTE Control Center does
this. On Linux nothing sends it, so the firmware keeps using the last value it got and the fan
sits at one fixed speed whatever the load. `waterforce-tempd` is a small userspace daemon that
reads your CPU temperature and sends it to the cooler every 1.5 seconds. The temperature also
appears on the cooler's LCD.

Unofficial. Not affiliated with or endorsed by GIGABYTE.

## Supported hardware

- AORUS WATERFORCE X 240 / 280 / 360 (USB ID `1044:7a4d`). Tested on the X360.
- CPU temperature from `k10temp` or `zenpower` (AMD Tctl/Tdie) or `coretemp` (Intel package).

Check the cooler is detected with `lsusb -d 1044:7a4d`.

## Requirements

- Linux with systemd
- Python 3.6 or newer (standard library only, no packages)

## Install

```bash
git clone https://github.com/D05Col/waterforce-temp-drivers.git
cd waterforce-temp-drivers
./install.sh
```

The script asks for sudo. It first sends one reading to check the cooler and the CPU sensor
work. Then it copies the daemon to `/usr/local/bin` and installs a systemd system service that
starts at boot, before anyone logs in, and restarts if it stops. Run `./install.sh` again
after pulling updates.

```bash
systemctl status waterforce-tempd       # is it running?
journalctl -u waterforce-tempd -b       # errors, e.g. cooler not found
./install.sh --uninstall                # stop and remove it
```

The service runs as root only so it can open the cooler's `/dev/hidraw` node. The unit drops
every capability and only allows hidraw devices, with no network and a read-only filesystem.

## Choosing a fan profile

This daemon only feeds the temperature. The firmware stores the selected profile itself, so
one picked in GIGABYTE Control Center on Windows keeps working. To change it on Linux, use
[omarchy-aorus-fan](https://github.com/D05Col/omarchy-aorus-fan). Its `bin/aorus-fan` script
works on any distro once you add the udev rule from its README:

```bash
aorus-fan set quiet       # zero | quiet | balance | default | performance | max
```

## How it works

It is a userspace daemon, not a kernel driver. It writes raw HID output reports to
`/dev/hidrawN` and never claims the device. The in-kernel `gigabyte_waterforce` hwmon driver
keeps working alongside it, so `sensors` still shows fan, pump and coolant readings.

All output reports are report ID `0x99` and 6144 bytes long:

| Command | Bytes | Meaning |
|---|---|---|
| `0xE0` | `99 E0 00 <cpu °C> …` | Host CPU temperature, used by the fan curve and shown on the LCD. GCC sends it about every 1.6 s. |
| `0xCD` | `99 CD <R> <G> <B>` | Set the LED colour. GCC animates effects (breathing) by streaming these about every 80 ms. |
| `0xE5` | `99 E5 01 <fan>` / `99 E5 02 <pump>` | Select a built-in profile. |
| `0xB6` | `99 B6` | Commit the profile. |
| `0xDA` | `99 DA` | Status query (RPM, duty, coolant). |

GCC also fills `0xE0` bytes 4..11 (for example `10 04 08 08 2d 00 0a 20`). These look like
more LCD stats. The fan curve ignores them, and this daemon sends only byte 3.

Measured on an X360 with the Quiet profile: a fake 30 °C gives 32% fan duty, a real ~40 °C
gives 44%, and 85 °C (or an all-core load at ~80 °C) gives 100%. Without the daemon the fan
was stuck at 56%.

**The firmware has no timeout.** It holds the last temperature until a new one arrives. If the
daemon stops while the CPU is cool, the fan stays slow under load. The service uses
`Restart=always` for this reason.

## Contributing

Captures from other models, or a decode of the remaining `0xE0` bytes, are welcome as issues
or pull requests.

## License

[MIT](LICENSE)
