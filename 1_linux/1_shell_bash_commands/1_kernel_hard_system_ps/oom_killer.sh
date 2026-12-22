# Linux OOM Killer & Memory Pressure (PSI) Diagnostics
# Automated parser in this repo:
#   1_linux/3_scripts_bash_python/python/oom_explain.py

# --- Inspect recent kernel OOM-killer events ---
journalctl -k -b | grep -Ei 'oom-kill|out of memory|killed process'
sudo dmesg -T | grep -Ei -C 5 'killed process'

# --- Pipe kernel log into maintained OOM explainer utility ---
journalctl -k -b | python3 ../../3_scripts_bash_python/python/oom_explain.py

# --- Check Linux Pressure Stall Information (PSI - memory thrashing before OOM)
cat /proc/pressure/memory
cat /proc/pressure/cpu
cat /proc/pressure/io

# --- Top processes by current OOM score (highest gets killed first) ---
for pid in /proc/[0-9]*; do
  [ -r "$pid/oom_score" ] || continue
  printf '%5s %6s %s\n' \
    "$(cat "$pid/oom_score" 2>/dev/null)" \
    "${pid#/proc/}" \
    "$(tr '\0' ' ' < "$pid/cmdline" 2>/dev/null | cut -c1-60)"
done | sort -rn | head -n 20

# --- Check cgroup v2 memory peak & OOM counter for a systemd service ---
systemctl status nginx | grep -E 'Memory|CGroup'
cat /sys/fs/cgroup/system.slice/nginx.service/memory.events 2>/dev/null

# --- Protect a critical daemon via systemd override (`OOMScoreAdjust=`) ---
# Range: -1000 (disable OOM kill) to +1000 (kill first)
# systemctl edit sshd.service -> [Service] OOMScoreAdjust=-900
