<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo/deltakit-moonraker-logo-dark.png">
    <img src="docs/logo/deltakit-moonraker-logo.png" alt="DeltaKit Moonraker logo: a delta printer with a moonraker badge" width="520">
  </picture>
</p>

# DeltaKit Moonraker (deltakit-moonraker)

*Formerly FLSUN_moonraker. Part of DeltaKit, the plugin family for FLSun printers. An existing install keeps working: the DeltaKit Updater renames the folder (`~/FLSUN_moonraker` to `~/deltakit-moonraker`) and the plugin name (`flsun_moonraker` to `deltakit-moonraker`) on its next run, leaving a link behind and accepting the old name for good.*

> **Easiest install: use [DeltaKit Updater](https://github.com/DIEHARDave/deltakit-updater).** Install DeltaKit Updater once, then turn on **DeltaKit Moonraker** in its **PLUGINS** window (a button in Mainsail's and Fluidd's Macros panel). It installs this plugin, keeps it updated and can remove it again. The manual steps under [Install](#install) still work.

> **Parts:** the printers, boards, readers and other gear that go with this project are listed at [projects.die-hard.net/gear](https://projects.die-hard.net/gear) (Amazon affiliate links).

Replaces the 2023 Moonraker that FLSun ships on the **FLSun T1, S1 and V400** (T1 Pro and S1 Pro too) with a current upstream release ([Moonraker v0.11.0](https://github.com/Arksine/moonraker/releases/tag/v0.11.0)), updated afterwards from Mainsail's or Fluidd's update manager like any other Moonraker.

Klipper and the stock screen are not touched.

> **FLSun S1 and S1 Pro: EXPERIMENTAL.** Nobody has run this on an S1 yet. The S1s have the same kind of Linux board as the T1 Pro (Rockchip RV1126 family, armv7, Debian 10, Python 3.7, the same `/home/pi` layout), and the installer doesn't check for a T1, so it should install the same way. The prebuilt Python and packages were built on a T1 Pro for that board. If you try it, please report what happens, problems or success, in an [issue](https://github.com/DIEHARDave/deltakit-moonraker/issues). Include `~/printer_data/logs/moonraker.log` and the installer's output.

> **FLSun V400 (Speeder Pad): supported, tested on a real V400.** Moonraker v0.11.0 runs on a V400, with FLSun's database converted on first start. Python and the packages come from this repo's Ubuntu prebuilt, falling back to a source build. The Speeder Pad has a different Linux board and an older folder layout, which the install leaves in place. See [FLSun V400](#flsun-v400-speeder-pad) first.

## What it does

Current Moonraker needs Python 3.10 or newer. FLSun's image is Debian 10 with Python 3.7, and FLSun deleted the compiler, the C headers and most of dpkg's file lists from it. So the installer:

1. **Points apt at archive.debian.org.** Debian 10 has left the regular mirrors, so FLSun's apt sources return 404. Its list is kept as `/etc/apt/sources.list.flsun`.
2. **Reinstalls the compiler and the `-dev` packages.** They're still marked as installed, so they're reinstalled rather than installed. To get there, apt:
   - removes `librtmp-dev` and `libvorbis-dev`, which FLSun shipped with missing dependencies. That breakage stops apt from installing anything, and their headers were deleted anyway.
   - updates libc6, libssl1.1, ncurses and libuuid1 to Debian 10's last security releases, which the `-dev` packages require. These are same-version patch updates; nothing else on the printer is upgraded.
3. **Installs Python 3.13** into `/usr/local` as `python3.13`, beside the system's Python 3.7. Klipper and FLSun's software keep using 3.7.
4. **Installs Moonraker from git** into `~/moonraker`, with a new `~/moonraker-env`.
5. **Moves FLSun's Moonraker aside.** `~/moonraker`, `~/moonraker-env` and the database are kept as `~/moonraker.flsun`, `~/moonraker-env.flsun` and `~/printer_data/database.flsun`.

Python and Moonraker's compiled packages (Pillow among them) come prebuilt from this repo's [release](https://github.com/DIEHARDave/deltakit-moonraker/releases/tag/prebuilt-1): a Debian 10 build for the T1 family, and an Ubuntu 20.04 build for the V400 (the two can't share one, as the glibc and linked libraries differ). `install.sh` picks the one for the printer and checks its SHA-256 hashes before using it. If they can't be downloaded, don't run, or `FROM_SOURCE=1` is set, it builds them on the printer instead, which adds about half an hour. The compiler is reinstalled either way, for packages a later Moonraker update needs and this repo has no build of.

The compiled packages stay on the printer, in `~/.local/share/deltakit-moonraker`, and a `pip.conf` in `~/moonraker-env` points pip at them. Without that, a Moonraker update that allows newer packages compiles them on the printer, which takes several minutes. With it, pip uses the build it has for as long as Moonraker accepts that version. Printers set up before this was added get it from DeltaKit Updater. To turn it off, replace `~/moonraker-env/pip.conf` with an empty file.

Moonraker components that plugins link into `~/moonraker/moonraker/components` (DeltaKit Updater, FLSUN_notify and DeltaKit Timelapse do) are linked into the new Moonraker too. On first start Moonraker converts FLSun's database to its newer format, so history, settings and update state carry over.

## Install

With [DeltaKit Updater](https://github.com/DIEHARDave/deltakit-updater): set `deltakit-moonraker: yes` in `deltakit_plugins.cfg`, or run `ENABLE_PLUGIN NAME=deltakit-moonraker`. [DeltaKit Klipper](https://github.com/DIEHARDave/deltakit-klipper) needs this plugin's Python and compiler, so install this one first, or turn both on at the same time.

**Install [DeltaKit Updater](https://github.com/DIEHARDave/deltakit-updater) first.** This plugin is meant to be used with it. FLSun's system image can't reach GitHub as shipped (wrong clock, missing certificate links, no https support in git). DeltaKit Updater fixes that, sets the clock at every boot and keeps the fixes in place. Without it, this plugin can't be downloaded or updated.

By hand: the printer must be idle. The install takes about 10 minutes, or about 45 when building from source, and Moonraker is down only for the last minute or so.

SSH into the printer as `pi` (the default password is `1`), then:

```sh
cd ~
git clone https://github.com/DIEHARDave/deltakit-moonraker.git deltakit-moonraker
printf '#!/bin/sh
echo 1
' > ~/.pw && chmod 700 ~/.pw
SUDO_ASKPASS=~/.pw nohup ~/deltakit-moonraker/install.sh > ~/printer_data/logs/deltakit-moonraker.log 2>&1 &
tail -f ~/printer_data/logs/deltakit-moonraker.log
```

When the log ends with `Done.`, press Ctrl+C and remove the password file with `rm ~/.pw`.

`nohup` keeps the install going if the SSH session drops, and `tail` follows it (Ctrl+C stops following, not the install). The installer uses `sudo`, and a build from source outlasts sudo's 15-minute password cache, so `SUDO_ASKPASS` hands it `pi`'s password (change the `1` if you changed it). If you'd rather type it, run `~/deltakit-moonraker/install.sh` on its own and stay connected; it asks when it needs it.

The installer can be run again at any time. Finished steps, such as the Python build, are skipped, and Moonraker stays at whatever version the update manager last installed. `MOONRAKER_REF=<tag or branch>` before the command switches Moonraker to that version.

If you use [DeltaKit Updater](https://github.com/DIEHARDave/deltakit-updater), update it first: older versions of its Moonraker component only work with FLSun's Moonraker.

## After installing

Moonraker shows up in the update manager (**Machine** page in Mainsail, **Settings → Software Updates** in Fluidd) and updates from there. FLSun's `moonraker.conf` sets `channel: dev` under `[update_manager]`, so it follows Moonraker's development branch; set `channel: stable` there to get releases only.

Klipper still shows as invalid in the update manager, as it did before: FLSun's Klipper isn't a git checkout.

### System packages

With apt working again, the update manager also lists **System** packages: about 170 of Debian 10's last security and bug-fix updates. **You don't need to install them.** The printer works the same either way, and nothing here or in the other FLSun plugins needs them. If you'd rather not see them, add `enable_system_updates: False` under `[update_manager]` in `moonraker.conf`.

They are safe to install if you want them. They were checked against a T1 Pro: Wi-Fi, SSH, udev, systemd and GStreamer on FLSun's image are Debian's own builds. The exception is the camera libraries (`libv4l-0`, `v4l-utils` and related packages), which FLSun built itself under Debian's version number. The installer holds them (`apt-mark hold`), so a system update leaves them alone, and the update manager may keep listing three of them as available. Install the updates while the printer is idle; Wi-Fi and SSH can drop for a moment while services restart.

If the update manager reports **Error updating system packages**, the packages are installed but a few weren't finished setting up. Moonraker installs system updates through PackageKit, which sometimes holds a lock that a package's setup also needs. Finish them over SSH with `sudo dpkg --configure -a`, then reboot. FLSun's image also had `ucf` broken, which stopped openssh-server from setting up; the installer repairs it.

Your print history, settings and update state carry over. Moonraker copies FLSun's database into its new format on first start; FLSun's original stays in `~/printer_data/database.flsun` for uninstalling.

Known issue: Moonraker v0.11.0's `/server/notifiers/list` API fails with "JinjaTemplate is not JSON serializable" when a notifier has an `attach` option (FLSUN_notify's do). This is a bug in Moonraker itself, and it only affects that listing; sending notifications doesn't use it.

## FLSun V400 (Speeder Pad)

**Tested on a real V400.** The V400 support is built from FLSun's Speeder Pad image V1.4. Moonraker v0.11.0 came up on a real V400 connected to Klipper, with FLSun's database converted on first start. **Reports are still welcome**, problems or success, in an [issue](https://github.com/DIEHARDave/deltakit-moonraker/issues), with the installer's output and `~/klipper_logs/moonraker.log`.

The Speeder Pad runs Ubuntu 20.04 (32-bit ARM) on an Allwinner board, with FLSun's July 2022 Moonraker on Python 3.8. So on the V400 the installer:

1. **Makes `~/printer_data` out of links** into FLSun's folders, which stay where they are: `config` to `~/klipper_config/printer_1`, `logs` to `~/klipper_logs`, `gcodes` to `~/gcode_files`. FLSun's factory reset, USB and printer-switch scripts keep working. [DeltaKit Klipper](https://github.com/DIEHARDave/deltakit-klipper#the-speeder-pads-folders) and [DeltaKit Updater](https://github.com/DIEHARDave/deltakit-updater#the-v400-speeder-pad) share it.
2. **Installs the missing `-dev` packages with apt.** Ubuntu's mirrors still work, so none of the Debian 10 repairs above are needed.
3. **Installs Python 3.13** from this repo's Ubuntu prebuilt (a separate build from the T1 family's Debian 10 one, which won't run on Ubuntu 20.04). If it can't be downloaded or doesn't run, it builds from source instead; allow an hour or more.
4. **Keeps FLSun's `moonraker.conf` as `moonraker.conf.flsun`**, then takes out the options current Moonraker no longer accepts (`database_path`, `config_path`, `log_path`, `enable_debug_logging`). It adds `validate_service: False` and `validate_config: False` under `[machine]`, so Moonraker doesn't rewrite FLSun's service file or move the config. `klippy_uds_address` stays, so Moonraker still finds FLSun's Klipper.
5. **Copies FLSun's database** (`~/.moonraker_database_1`) to `~/printer_data/database`. Moonraker converts the copy on first start; FLSun's own stays as it is.

FLSun's `~/moonraker` and `~/moonraker-env` are kept as `*.flsun`, as on the T1, and `moonraker.service` isn't changed.

To install by hand, SSH in as `pi` with the printer idle. The password on FLSun's V1.4 image seems to be `flsun_123` (FLSun's own reset script uses it); older images use `flsun`.

```sh
cd ~
git clone https://github.com/DIEHARDave/deltakit-moonraker.git deltakit-moonraker
printf '#!/bin/sh
echo flsun_123
' > ~/.pw && chmod 700 ~/.pw
SUDO_ASKPASS=~/.pw nohup ~/deltakit-moonraker/install.sh > ~/klipper_logs/deltakit-moonraker.log 2>&1 &
tail -f ~/klipper_logs/deltakit-moonraker.log
```

When the log ends with `Done.`, press Ctrl+C and remove the password file with `rm ~/.pw`.

Not known yet: how FLSun's Klipper (Python 2.7), KlipperScreen, Mainsail and moonraker-timelapse get on with Moonraker v0.11. The way back is the [uninstaller](#uninstall). On the V400, it puts back FLSun's `moonraker.conf` and removes the copied database and the rest of what the new Moonraker made in `~/printer_data`. Once no other DeltaKit part uses `~/printer_data`, it removes the folder too.

## Updating the prebuilt files

When a new Moonraker release changes its package versions, install it with `MOONRAKER_REF=<tag> ~/deltakit-moonraker/install.sh`, then run `~/deltakit-moonraker/tools/build-prebuilt.sh`. It writes the Python and wheel archives to `~/prebuilt`, named for the printer's OS, and prints their hashes. Build on a **T1 Pro** for the `buster` assets and on a **V400** for the `ubuntu2004` assets (each family needs its own: the glibc and linked libraries differ). Publish them to the release `PREBUILT_URL` points at, then update the file names and hashes in `prebuilt.sh` — the first set is buster's, the second Ubuntu's. Until then, installs still work: pip uses the wheels Moonraker accepts and builds the rest. Only a raised minimum version, or an exact version this release doesn't have, needs new ones.

## Uninstall

```sh
~/deltakit-moonraker/uninstall.sh
rm -rf ~/deltakit-moonraker
```

This puts FLSun's Moonraker, its venv and its database back. Anything Moonraker saved after the switch, such as print history and settings, is lost. Python 3.13, the compiler, the archive.debian.org apt sources and the camera-library holds stay; they don't affect FLSun's software.

## License

GPL-3.0. See [LICENSE](LICENSE).
