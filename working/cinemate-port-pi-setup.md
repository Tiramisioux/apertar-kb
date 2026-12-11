# A Pi on `cinemate-port`: what it needs (2026-12-03, updated 2026-12-12)

The one-time steps that make a Pi run the `cinemate-port` branches of Core and UI, gathered from the Core README
(`README.md` on `cinemate-port`, the section named in each row) and the fork log. Claude runs nothing with `sudo`:
Patrik types those lines. A card restored from an SD backup image already has steps 1–6; on such a card do 7 and 8.

| # | What | How (on the Pi) | README section | Check |
| --- | --- | --- | --- | --- |
| 1 | Repos on `cinemate-port` | `git -C ~/ApertarCore checkout cinemate-port`, same for `~/ApertarUI`; the Mac publishes them (`apertar_publish.sh`) | – | `git branch --show-current` |
| 2 | Build Core and UI | `cmake --build ~/ApertarCore-build -j2`, `cmake --build ~/ApertarUI/build -j2`, then `sudo systemctl restart apertar-core apertar-ui-direct` | Building From Source | WebUI on `:8000` |
| 3 | imx585 driver `cinemate-port` | `~/drivers/imx585-v4l2-driver` on `cinemate-port`, `./setup.sh` (DKMS) | – (`architecture/drivers.md`) | `list_sensor_modes` crops |
| 3b | imx283 driver `cinemate-port` (IMX283 camera) | `~/drivers/imx283-v4l2-driver` on `cinemate-port`, `./setup.sh` (DKMS; it runs `sudo dkms …` and installs `imx283.dtbo` to `/boot/overlays`, which on this image is a symlink to `/boot/firmware/overlays`) | Pinefeat CEF168 EF lens adapter | `grep -ac cef168-other-port /boot/firmware/overlays/imx283.dtbo` prints 1 or more |
| 4 | imx477 driver 0.0.3 (IMX477 + Pinefeat `cef168`) | `git clone -b apertar https://github.com/Tiramisioux/imx477-v4l2-driver.git ~/drivers/imx477-v4l2-driver`, then `./setup.sh` | Pinefeat CEF168 EF lens adapter | `ls /lib/modules/$(uname -r)/updates/dkms/` lists `cef168.ko.xz` |
| 5 | Root helpers + sudoers | `sudo install -m 0755 -o root -g root ~/ApertarCore/scripts/<helper> /usr/local/libexec/<helper>` and `sudo install -m 0440 ~/ApertarCore/config/<helper>.sudoers /etc/sudoers.d/<helper>` for `apertar-boot-config`, `apertar-media-trim`, `apertar-sd-backup`; `apertar-media-tune` with `config/apertar-media.sudoers`. `sudo visudo -cf` each | Boot Config, Trim the recording drive, Back up the SD card, Write-path knobs | `sudo -n -l` lists them |
| 6 | Tools and tuning | `sudo apt install xz-utils parted e2fsprogs rsync`, PiShrink in `/usr/local/bin/pishrink.sh`; `imx585_clearHDR.json` in `~/Tuning-Files/defaults-pisp/` | System tools; Tuning | `pishrink.sh -h` |
| 7 | Lens adapter on the camera's port: `,cef168` on the sensor line | **Core does it at start** (Core `cinemate-port`, after step 4 and the `apertar-boot-config` helper) for an `imx477`, `imx585` or `imx283` line whose installed overlay has the CEF168 node: the Lens adapter card names the changed line. Reboot once. Off: `[lens] auto_overlay=false`. By hand: add `,cef168` to the active `dtoverlay=…` line (`[pi5]` section on a Pi 5) | Pinefeat CEF168 EF lens adapter | after the reboot: Lens adapter card "Adapter: found", `ls /sys/bus/i2c/devices/` lists `10-000d` (cam0) |
| 7b | Autofocus (`rpi.af`) | **Core does it at every camera start** with a calibrated lens on the adapter: it loads a copy of the tuning file in use with `rpi.af` built from the lens's calibration (`~/.cache/apertar-core/tuning/<stem>_af.json`). Every tuning file gets it (default, Clear HDR, a picked file); one with its own `rpi.af` stays as it is. `imx585_clearHDR.json` stays without `rpi.hdr`. Calibrate the lens once in the Lens panel (lens switch on AF) | Pinefeat CEF168 EF lens adapter | log `ApertarCore lens AF:` names the file; AF continuous focuses, manual leaves the lens alone. Both the lens switch and Apertar's AF mode must be on AF for autofocus; pots (`lens_focus`) and encoders (`lens_focus_up/down`) need the lens switch on AF and AF mode Manual |
| 7c | Lens adapter on the other port (15-pin CEF168 with an IMX283: the sensor on CAM0, the adapter cabled to CAM1 for its I²C) | After step 3b. WebUI Settings → **config.txt** card: Camera 0 = IMX283, Camera 1 = None, **Pinefeat CEF168 = Other port**, Save & Reboot. It writes `dtoverlay=imx283,cam0,cef168-other-port`; Core's start-up edit (step 7) leaves a line with `cef168-other-port` as it is. Default: Same port as the camera | Pinefeat CEF168 EF lens adapter | after the reboot: `ls /sys/bus/i2c/devices/` lists `0-000d` (CAM1 = `i2c-0`), the Lens adapter card "Adapter: found". Checked 2026-12-12: lens and iris read on the IMX283 Pi |
| 8 | A card restored from an SD backup image | the root is the image's size; grow it: `sudo raspi-config nonint do_expand_rootfs`, reboot | Back up the SD card | `df -h /` shows the card's size |

Order: 4 before 7 (a `cef168` node without `cef168.ko` keeps the sensor waiting; Core only adds it when the module is
installed), 3b and 4 before 7c. 7, 7c and 8 can share one reboot.

History: 2026-12-03, the clone booted from `Apertar_SD_20261203_225448.img` showed "No adapter": driver 0.0.3 was
installed, the config.txt line had no `,cef168` (the source card had the same line). That led to step 7's automatic edit.
2026-12-12, the IMX283 Pi with a 15-pin CEF168: the adapter does not fit the IMX283's 22-pin ribbon, so it sits on CAM1
for I²C only. That led to the overlay parameter `cef168-other-port` (imx283 driver `a0e8a47`) and step 7c.
