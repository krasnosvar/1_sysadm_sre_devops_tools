#!/usr/bin/env bash
# Android ADB diagnostics and rootless bloatware cleanup (--user 0).
# Copy-paste runbook: execute only the block matching your connected phone.

if [[ "${BASH_SOURCE[0]:-$0}" == "$0" && "${1:-}" != "--syntax-only" ]]; then
  echo "Reference runbook: copy and run the needed section (see README.md)."
  exit 0
fi

# ============================================================================
# 1. CONNECTION, DEVICE INFO, AND PACKAGE BACKUP (RUN FIRST)
# ============================================================================

# Verify USB debugging authorization (device state must be "device")
adb devices -l

# Print phone brand, model, Android release, security patch, and firmware ID
adb shell '
  printf "Brand:   %s\nModel:   %s\nAndroid: %s (SDK %s)\n" \
    "$(getprop ro.product.brand)" \
    "$(getprop ro.product.model)" \
    "$(getprop ro.build.version.release)" \
    "$(getprop ro.build.version.sdk)"
  printf "Patch:   %s\nBuild:   %s\n" \
    "$(getprop ro.build.version.security_patch)" \
    "$(getprop ro.build.display.id)"
'

# Save a sorted snapshot of all user-0 packages before removing anything
model=$(adb shell getprop ro.product.model | tr -d '\r' | tr ' /' '__')
backup_file="packages_${model}_$(date +%F).txt"
adb shell pm list packages --user 0 | tr -d '\r' | sed 's/^package://' \
  | sort > "$backup_file"
printf 'Saved %s (%d packages)\n' "$backup_file" "$(wc -l < "$backup_file")"


# ============================================================================
# 2. PACKAGE DISCOVERY AND INSPECTION
# ============================================================================

# List all active user-0 packages (clean, sorted)
adb shell pm list packages --user 0 | tr -d '\r' | sed 's/^package://' | sort

# List preinstalled system (-s), user-installed (-3), or disabled (-d) apps
adb shell pm list packages -s --user 0 | tr -d '\r' | sed 's/^package://' | sort
adb shell pm list packages -3 --user 0 | tr -d '\r' | sed 's/^package://' | sort
adb shell pm list packages -d --user 0 | tr -d '\r' | sed 's/^package://' | sort

# Filter ODM / MediaTek bloatware candidates (DoBest, Prize, EasyControl, MTK)
adb shell pm list packages --user 0 | tr -d '\r' | sed 's/^package://' \
  | grep -Ei 'dobest|prize|^com\.pri\.|easycontrol|mediatek|duraspeed|logger' \
  | sort

# Identify package name of the app currently open in the foreground
adb shell dumpsys window | grep -E 'mCurrentFocus|mFocusedApp'

# Show APK file location on device (/system, /product, /vendor, or /data)
adb shell pm path com.mediatek.duraspeed

# Check active Device Admins (active admins block uninstall and disable)
adb shell dumpsys device_policy | grep -i admin


# ============================================================================
# 3. MEDIATEK DURASPEED BACKGROUND KILLER
# ============================================================================

# Disable MediaTek DuraSpeed global flag so background VPNs, messengers, and
# push notifications are not killed aggressively after screen-off
adb shell settings get global setting.duraspeed.enabled
adb shell settings put global setting.duraspeed.enabled 0


# ============================================================================
# 4. ULEFONE DEBLOAT PROFILE (USER 0)
# ============================================================================
# Removes packages for user 0; falls back to disable-user if a vendor system
# APK blocks uninstall. System partitions stay untouched (OTA-safe).
# Note: removing com.google.android.apps.adm disables Find My Device, and
# com.google.android.apps.safetyhub disables Personal Safety / Emergency SOS.

ok=0; dis=0; skip=0; fail=0
while read -r pkg note; do
  [[ -z "$pkg" || "$pkg" == \#* ]] && continue
  out=$(adb shell pm uninstall --user 0 "$pkg" </dev/null 2>&1 | tr -d '\r')
  if [[ "$out" == "Success" ]]; then
    printf 'REMOVED  %-41s %s\n' "$pkg" "$note"
    ok=$((ok + 1))
  elif [[ "$out" == *"not installed for 0"* ]]; then
    printf 'ABSENT   %-41s %s\n' "$pkg" "$note"
    skip=$((skip + 1))
  else
    fb=$(adb shell pm disable-user --user 0 "$pkg" </dev/null 2>&1 | tr -d '\r')
    if [[ "$fb" == *"disabled-user"* ]]; then
      printf 'DISABLED %-41s %s\n' "$pkg" "$note"
      dis=$((dis + 1))
    else
      printf 'FAILED   %-41s %s (%s)\n' "$pkg" "$note" "$out"
      fail=$((fail + 1))
    fi
  fi
done <<'EOF'
# DoBest / EasyControl ODM bloatware
com.dobest.onekeyclean                    One-key RAM/junk cleaner
com.dobest.cleanlib                       DoBest cleaner engine
com.dobest.securitycenter                 Vendor optimizer center
com.dobest.themecenter                    Vendor theme/wallpaper app
com.dobest.search                         Desktop global search bar
com.dobest.dynamic                        Dynamic capsule animation
com.easycontrol.customercenter            After-sales support app
com.easycontrol.customersys               Support background service

# Prize / DokeOS vendor overlays and assistants
com.prize.funnysound                      Sound effects toy app
com.pri.storemode                         Retail store demo mode
com.pri.childrenspace                     Kids mode launcher
com.pri.gamespace                         Game booster overlay
com.pri.smartfloatball                    Floating assistive ball
com.pri.icebox                            App freezer folder
com.pri.bgvideo                           Screen-off video helper
com.pri.recordai                          AI voice recorder helper
com.pri.aitext                            AI writing assistant
com.pri.bluetoothspeak                    Bluetooth intercom app
com.pri.dynamicwindow                     Notch dynamic window

# MediaTek background killer, debuggers, and legacy voice tools
com.mediatek.duraspeed                    Aggressive background killer
com.debug.loggerui                        MTK modem/kernel debug log
com.mediatek.voicecommand                 MTK legacy voice commands
com.mediatek.voiceunlock                  MTK voice unlock service

# Google preinstalled media, wellbeing, and telemetry
com.google.android.videos                 Google TV / Movies
com.google.android.apps.tachyon           Google Meet (Duo)
com.google.android.apps.wellbeing         Digital Wellbeing tracker
com.google.android.apps.youtube.music     YouTube Music
com.google.android.youtube                YouTube client
com.google.android.marvin.talkback        TalkBack screen reader
com.google.android.feedback               Google crash/feedback agent

# Google Find My Device and Personal Safety (remove only if unwanted)
com.google.android.apps.adm               Find My Device remote lock
com.google.android.apps.safetyhub         Personal Safety / SOS alerts
EOF
printf 'Summary: %d removed, %d disabled, %d absent, %d failed\n' \
  "$ok" "$dis" "$skip" "$fail"


# ============================================================================
# 5. RUGONE DEBLOAT PROFILE (USER 0)
# ============================================================================
# On RugOne firmware, com.pri.bgvideo often rejects pm uninstall --user 0;
# the loop below automatically falls back to pm disable-user --user 0.

ok=0; dis=0; skip=0; fail=0
while read -r pkg note; do
  [[ -z "$pkg" || "$pkg" == \#* ]] && continue
  out=$(adb shell pm uninstall --user 0 "$pkg" </dev/null 2>&1 | tr -d '\r')
  if [[ "$out" == "Success" ]]; then
    printf 'REMOVED  %-41s %s\n' "$pkg" "$note"
    ok=$((ok + 1))
  elif [[ "$out" == *"not installed for 0"* ]]; then
    printf 'ABSENT   %-41s %s\n' "$pkg" "$note"
    skip=$((skip + 1))
  else
    fb=$(adb shell pm disable-user --user 0 "$pkg" </dev/null 2>&1 | tr -d '\r')
    if [[ "$fb" == *"disabled-user"* ]]; then
      printf 'DISABLED %-41s %s\n' "$pkg" "$note"
      dis=$((dis + 1))
    else
      printf 'FAILED   %-41s %s (%s)\n' "$pkg" "$note" "$out"
      fail=$((fail + 1))
    fi
  fi
done <<'EOF'
# DoBest / EasyControl ODM bloatware
com.dobest.onekeyclean                    One-key RAM/junk cleaner
com.dobest.cleanlib                       DoBest cleaner engine
com.dobest.themecenter                    Vendor theme/wallpaper app
com.easycontrol.customercenter            After-sales support app
com.easycontrol.customersys               Support background service

# Prize vendor overlays and preinstalls
com.prize.funnysound                      Sound effects toy app
com.pri.bluetoothspeak                    Bluetooth intercom app
com.pri.dynamicwindow                     Notch dynamic window
com.pri.sidebar                           Edge quick-launch sidebar
com.pri.floatball                         Floating touch ball
com.pri.smartfloatball                    Smart floating ball
com.pri.pedometer                         Built-in step counter
com.pri.bgvideo                           Screen-off video (disables)
com.pri.clonedata                         Phone clone migration app

# MediaTek background killer, debuggers, and legacy voice tools
com.mediatek.duraspeed                    Aggressive background killer
com.debug.loggerui                        MTK modem/kernel debug log
com.mediatek.voicecommand                 MTK legacy voice commands
com.mediatek.voiceunlock                  MTK voice unlock service

# Google preinstalled apps, wellbeing, and telemetry
com.google.android.apps.wellbeing         Digital Wellbeing tracker
com.google.android.feedback               Google crash/feedback agent
com.google.android.marvin.talkback        TalkBack screen reader
com.google.android.apps.subscriptions.red Google One backup/storage

# Google Find My Device and Personal Safety (remove only if unwanted)
com.google.android.apps.adm               Find My Device remote lock
com.google.android.apps.safetyhub         Personal Safety / SOS alerts
EOF
printf 'Summary: %d removed, %d disabled, %d absent, %d failed\n' \
  "$ok" "$dis" "$skip" "$fail"


# ============================================================================
# 6. POST-CLEANUP CACHE TRIM, BATTERY WHITELIST, AND REBOOT
# ============================================================================

# Exempt critical background apps (VPN, messengers) from Android Doze
adb shell dumpsys deviceidle whitelist +com.wireguard.android

# Check battery status and health counters
adb shell dumpsys battery

# Trim residual app caches and reboot the phone
adb shell pm trim-caches 999G
adb reboot


# ============================================================================
# 7. ROLLBACK / RESTORE WITHOUT FACTORY RESET
# ============================================================================

# Restore a system package previously removed with "pm uninstall --user 0"
adb shell cmd package install-existing com.google.android.apps.adm

# Re-enable a package previously disabled with "pm disable-user --user 0"
adb shell pm enable com.pri.bgvideo

# Show packages present in backup snapshot that are no longer active for user 0
comm -23 "$backup_file" <(
  adb shell pm list packages --user 0 | tr -d '\r' | sed 's/^package://' | sort
)
