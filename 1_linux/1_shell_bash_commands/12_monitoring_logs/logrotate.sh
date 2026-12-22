# logrotate & systemd-journald retention

# --- Dry-run test a logrotate rule without rotating files (`-d` debug) ---
sudo logrotate -d /etc/logrotate.d/nginx

# --- Force immediate rotation (`-f` force, `-v` verbose) ---
sudo logrotate -vf /etc/logrotate.d/nginx

# --- Check last rotation timestamps ---
cat /var/lib/logrotate/logrotate.status

# --- Safe application logrotate template (`copytruncate` vs `postrotate`) ---
# Prefer signaling the daemon to reopen FDs; use `copytruncate` only when the
# process cannot reopen log files via SIGHUP/USR1:
#
# /var/log/myapp/*.log {
#     daily
#     rotate 14
#     size 100M
#     compress
#     delaycompress
#     missingok
#     notifempty
#     create 0640 myapp adm
#     sharedscripts
#     postrotate
#         systemctl kill -s USR1 myapp.service >/dev/null 2>&1 || true
#     endscript
# }

# --- systemd-journald disk usage & immediate cleanup ---
journalctl --disk-usage
sudo journalctl --vacuum-size=1G
sudo journalctl --vacuum-time=14d
