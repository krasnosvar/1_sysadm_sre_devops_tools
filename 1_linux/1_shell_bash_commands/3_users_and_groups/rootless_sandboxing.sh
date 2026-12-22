# Rootless Application Sandboxing on Linux (Flatpak, Bubblewrap, systemd --user)
# Protects ~/.ssh, ~/.aws, ~/.kube, and ~/.gnupg without root privileges.

# --- 1. Flatpak user-level filesystem hardening ---
flatpak list --user
flatpak info --show-permissions us.zoom.Zoom

# Block all user Flatpaks from reading sensitive credential directories:
flatpak override --user \
  '--nofilesystem=~/.ssh' \
  '--nofilesystem=~/.aws' \
  '--nofilesystem=~/.kube' \
  '--nofilesystem=~/.gnupg'

# Inspect active global and per-app user overrides:
flatpak override --user --show
flatpak override --user --nofilesystem=home com.slack.Slack
flatpak override --user --reset com.slack.Slack

# --- 2. Bubblewrap (`bwrap`) - sandbox any untrusted CLI or AI agent ---
# Runs a binary with read-only /usr, isolated /tmp, and access ONLY to the
# current project directory ($PWD), completely hiding ~/.ssh, ~/.aws, ~/.kube:
bwrap \
  --ro-bind /usr /usr \
  --symlink usr/lib64 /lib64 \
  --symlink usr/lib /lib \
  --symlink usr/bin /bin \
  --ro-bind /etc/resolv.conf /etc/resolv.conf \
  --ro-bind /etc/ssl /etc/ssl \
  --ro-bind /etc/pki /etc/pki \
  --proc /proc \
  --dev /dev \
  --tmpfs /tmp \
  --tmpfs "$HOME" \
  --bind "$PWD" "$PWD" \
  --chdir "$PWD" \
  --unshare-all \
  --share-net \
  --die-with-parent \
  -- /bin/bash

# Drop `--share-net` above to run a tool with zero network access!

# --- 3. systemd --user transient sandboxed execution ---
systemd-run --user --pty --same-dir \
  -p PrivateTmp=yes \
  -p NoNewPrivileges=yes \
  -p InaccessiblePaths="$HOME/.ssh $HOME/.aws $HOME/.kube $HOME/.gnupg" \
  -- /bin/bash
