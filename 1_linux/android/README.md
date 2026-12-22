# Android ADB Phone Cleanup

Rootless ADB diagnostics and bloatware removal commands for Android
phones. Each `.sh` file is a copy-paste reference runbook rather than a
blind one-shot script - run only the section matching the connected
device:

- [`adb_cleanup_phones.sh`](adb_cleanup_phones.sh) - Ulefone and RugOne
  profiles on MediaTek / Prize / DoBest firmware
- [`adb_sony_xperia_10_4.sh`](adb_sony_xperia_10_4.sh) - Sony Xperia 10
  IV rootless ADB cleanup profile
- [`adb_cleanup_oneplus_15.sh`](adb_cleanup_oneplus_15.sh) - OnePlus 15
  (OxygenOS / ColorOS) rootless ADB cleanup profile

## Prerequisites

Install `adb` on the Linux workstation:

```bash
# Fedora
sudo dnf install -y android-tools

# Ubuntu / Debian
sudo apt install -y adb
```

Enable USB Debugging on the phone:

1. Open **Settings -> About phone** and tap **Build number** 7 times.
2. Open **Settings -> System -> Developer options** and enable
   **USB debugging**.
3. Connect the phone over USB, run `adb devices -l`, and accept the RSA key
   prompt on the phone screen.

## How `--user 0` Cleanup Works

- `pm uninstall --user 0 <pkg>` unlinks the app for the primary user (`0`)
  without root or bootloader unlock.
- Read-only `/system`, `/product`, and `/vendor` partitions are not modified,
  so OTA firmware updates continue to work normally.
- If a vendor package blocks `pm uninstall --user 0` (such as
  `com.pri.bgvideo` on RugOne), the loop automatically falls back to
  `pm disable-user --user 0 <pkg>`.
- Any removed or disabled package can be restored without a factory reset
  (factory reset also restores all preinstalled apps).

## Workflow

1. **Inspect and back up** (Section 1 of
   [`adb_cleanup_phones.sh`](adb_cleanup_phones.sh)): verify `adb devices -l`
   and save `packages_<model>_<date>.txt` before removing anything.
2. **Disable MediaTek DuraSpeed** (Section 3): turn off
   `setting.duraspeed.enabled` so background VPNs, messengers, and push
   notifications are not killed after screen-off.
3. **Run the phone profile** (Section 4 for Ulefone, Section 5 for RugOne):
   paste the `while read` block into Bash or Zsh. Output shows aligned status
   per package (`REMOVED`, `DISABLED`, `ABSENT`, `FAILED`) and a final count.
4. **Trim caches and reboot** (Section 6): run `adb shell pm trim-caches 999G`
   and `adb reboot`.

## Package Groups Covered

- **DoBest / EasyControl / Prize ODM bloatware** (`com.dobest.*`,
  `com.easycontrol.*`, `com.prize.*`, `com.pri.*`): RAM cleaners, theme
  stores, floating balls, sidebar overlays, kids/game/store modes, and AI
  assistants.
- **MediaTek background killer and debuggers** (`com.mediatek.duraspeed`,
  `com.debug.loggerui`, `com.mediatek.voice*`): aggressive background process
  killer, modem/kernel logger UI, and legacy voice unlock/commands.
- **Google preinstalled apps**: YouTube, YouTube Music, Google TV, Meet,
  Google One, Digital Wellbeing, TalkBack, and feedback agent.

## Cautions Before Running

Review the final lines of the package list before pasting if you rely on these
features:

- `com.google.android.apps.adm` - **Google Find My Device** (removing it
  disables remote locate, lock, and wipe).
- `com.google.android.apps.safetyhub` - **Personal Safety** (Emergency SOS,
  crash/crisis alerts, emergency sharing).
- `com.google.android.marvin.talkback` - **Android Accessibility Suite**
  (TalkBack screen reader).
- `com.dobest.securitycenter` - vendor optimizer center on Ulefone; keep if a
  specific ROM build ties app auto-start toggles exclusively to it.

## Restore a Package

```bash
# Reinstall a package removed with "pm uninstall --user 0"
adb shell cmd package install-existing com.google.android.apps.adm

# Re-enable a package disabled with "pm disable-user --user 0"
adb shell pm enable com.pri.bgvideo
```
