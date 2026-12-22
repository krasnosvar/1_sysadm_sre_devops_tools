#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# FEDORA x86_64 WORKSTATION SETUP (IDEMPOTENT, ROOTLESS-FIRST BY APP TYPE)
# =============================================================================
# Safe to re-run at any time: every step checks existing packages/binaries first.
# Root (`sudo dnf`) is used ONLY for base OS packages, network/hardware tools,
# and Docker CE. GUI apps (`flatpak --user`), release CLIs (`~/.local/bin` via
# tools.lock + SHA-256), and language CLIs (`uv tool`, `~/.local`, `~/.cargo`)
# install in $HOME without root.
#
# CONTENTS (mirrors fedora_docs.sh):
#   01. BASE OS & SANDBOXES      - dnf upgrade, RPM Fusion, Flathub user sandbox
#   02. SYSTEM UTILITIES         - modern CLI, monitoring, tracing, backups
#   03. DESKTOP APPS             - office, media, graphics, 3D/CAD, PDF, notes
#   04. VIRTUALIZATION           - libvirt / KVM / QEMU (qemu:///session)
#   05. SECURITY                 - KeePassXC
#   06. BROWSERS                 - Chromium, Chrome, Brave, Vivaldi, Opera, Tor
#   07. NETWORK & VPN            - diagnostics, OpenVPN, WireGuard, v2rayN
#   08. DATABASE TOOLS           - psql/mysql/sqlite, pgcli/usql, DBeaver
#   09. DEVOPS & CLOUD           - OpenTofu, Docker CE + Podman, K8s, AWS, Helm
#   10. ARDUINO & ELECTRONICS    - Arduino IDE 2, minicom, esptool
#   11. PROGRAMMING LANGUAGES    - Node, Python/uv, Ruby, Go, Java, Rust, Nvim
#   12. TESTING & COLLABORATION  - httpie, k6, grpcurl, Insomnia, Slack, Zoom
# =============================================================================

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
LOCKFILE="$SCRIPT_DIR/tools.lock"
# shellcheck source=lib_fedora_setup.sh
. "$SCRIPT_DIR/lib_fedora_setup.sh"

[ "$#" -eq 0 ] \
  || die "No flags required; run ./1_fedora-desktop-44-update.sh (idempotent)."

require_not_root
require_fedora_x86_64
verify_tools_lock_file "$LOCKFILE"

# shellcheck disable=SC1091
. /etc/os-release
[ "${ID:-}" = "fedora" ] || die "This script supports Fedora only."
FEDORA_VERSION="${VERSION_ID%%.*}"

HELM_SECRETS_VERSION="v4.6.5"
HELM_DIFF_VERSION="v3.12.3"
USQL_VERSION="v0.21.6"
V2RAYN_VERSION="7.25.6"
V2RAYN_GPG_FPR="76945E9F3E9A168F8070F195805D661C134DFAF68903C199463C31E5AE903AE0"


# =============================================================================
# 01. BASE OS & SANDBOXES
# =============================================================================
log "=== 01. BASE OS & SANDBOXES ==="
sudo dnf upgrade -y --refresh
sudo dnf config-manager setopt fedora-cisco-openh264.enabled=1
enable_rpmfusion_if_missing "$FEDORA_VERSION"

dnf_install_if_missing \
  git wget gnupg2 ca-certificates curl unzip tar dnf-plugins-core flatpak

ensure_local_bin_path "$INSTALL_BIN_DIR"
flatpak_ensure_flathub_user
flatpak_harden_user_overrides


# =============================================================================
# 02. SYSTEM UTILITIES
# =============================================================================
log "=== 02. SYSTEM UTILITIES ==="
dnf_install_if_missing \
  sysstat htop btop atop iotop iftop nethogs \
  lsof strace ltrace smartmontools lm_sensors \
  intel-gpu-tools radeontop nvtop skanpage \
  fd-find ripgrep direnv tree screen \
  fzf bat eza ncdu zoxide git-delta tealdeer lazygit \
  trash-cli pv pigz moreutils \
  rsync rclone restic borgbackup


# =============================================================================
# 03. DESKTOP APPS (Multimedia, Office, Design, 3D/CAD, PDF, Notes)
# =============================================================================
log "=== 03. DESKTOP APPS ==="
dnf_install_if_missing \
  pdftk-java libreoffice-langpack-ru libheif-freeworld ffmpeg-libs

flatpak_user_install_if_missing flathub \
  org.libreoffice.LibreOffice \
  org.gimp.GIMP \
  org.inkscape.Inkscape \
  org.blender.Blender \
  org.audacityteam.Audacity \
  org.videolan.VLC \
  io.mpv.Mpv \
  com.obsproject.Studio \
  org.kde.kdenlive \
  org.kde.krita \
  org.openshot.OpenShot \
  org.shotcut.Shotcut \
  org.freecad.FreeCAD \
  org.openscad.OpenSCAD \
  org.kicad.KiCad \
  com.calibre_ebook.calibre \
  org.flameshot.Flameshot \
  org.kde.ktorrent \
  md.obsidian.Obsidian


# =============================================================================
# 04. VIRTUALIZATION
# =============================================================================
log "=== 04. VIRTUALIZATION ==="
# Prefer user-mode `qemu:///session` (uses /dev/kvm seat ACLs without root).
# xorriso provides mkisofs required by OpenTofu/Terraform libvirt cloud-init.
dnf_install_if_missing \
  libvirt-client virt-install virt-manager qemu-kvm xorriso


# =============================================================================
# 05. SECURITY
# =============================================================================
log "=== 05. SECURITY ==="
flatpak_user_install_if_missing flathub org.keepassxc.KeePassXC


# =============================================================================
# 06. BROWSERS
# =============================================================================
log "=== 06. BROWSERS ==="
dnf_install_if_missing chromium

flatpak_user_install_if_missing flathub \
  com.google.Chrome \
  com.brave.Browser \
  com.vivaldi.Vivaldi \
  com.opera.Opera \
  one.ablaze.floorp \
  org.torproject.torbrowser-launcher


# =============================================================================
# 07. NETWORK & VPN
# =============================================================================
log "=== 07. NETWORK & VPN ==="
net_pkgs=(
  arp-scan mtr wireshark traceroute arping sngrep
  nmap nmap-ncat iperf3 tcpdump whois bind-utils telnet socat
  ethtool iproute-tc iw wavemon aircrack-ng sshpass openldap-clients
  sshuttle
  openvpn NetworkManager-openvpn
  openconnect NetworkManager-openconnect
  wireguard-tools openfortivpn
)
if rpm -q plasma-desktop >/dev/null 2>&1; then
  net_pkgs+=(plasma-nm)
fi
dnf_install_if_missing "${net_pkgs[@]}"

flatpak_user_install_if_missing flathub \
  org.remmina.Remmina \
  org.filezillaproject.Filezilla

install_v2rayn_user "$V2RAYN_VERSION" "$V2RAYN_GPG_FPR"


# =============================================================================
# 08. DATABASE TOOLS
# =============================================================================
log "=== 08. DATABASE TOOLS ==="
dnf_install_if_missing postgresql mariadb sqlite python3 uv pipx golang

uv_tool_install_if_missing pgcli mycli litecli
install_go_tool_if_missing usql "github.com/xo/usql@${USQL_VERSION}"

flatpak_user_install_if_missing flathub \
  io.dbeaver.DBeaverCommunity \
  org.sqlitebrowser.sqlitebrowser


# =============================================================================
# 09. DEVOPS, CONTAINERS & CLOUD
# =============================================================================
log "=== 09. DEVOPS, CONTAINERS & CLOUD ==="
# Docker CE + Podman side-by-side (without podman-docker so /usr/bin/docker
# and sockets never conflict).
install_docker_ce_if_missing
dnf_install_if_missing \
  podman jq yq age opentofu go-task trivy k9s helm kustomize awscli2 gh jsonnet
enable_user_podman_socket

install_locked_tool "$LOCKFILE" \
  kubectl \
  terragrunt \
  tflint \
  stern \
  dive \
  lazydocker \
  kind \
  krew \
  kubectl-node_shell \
  kops \
  aws-iam-authenticator \
  sops \
  helmfile \
  istioctl

install_krew_plugins neat tree topology who-can ctx ns sudo view-allocations
install_helm_plugins "$HELM_SECRETS_VERSION" "$HELM_DIFF_VERSION"


# =============================================================================
# 10. ARDUINO & ELECTRONICS
# =============================================================================
log "=== 10. ARDUINO & ELECTRONICS ==="
dnf_install_if_missing minicom esptool
flatpak_user_install_if_missing flathub cc.arduino.IDE2


# =============================================================================
# 11. PROGRAMMING LANGUAGES & EDITORS
# =============================================================================
log "=== 11. PROGRAMMING LANGUAGES & EDITORS ==="
dnf_install_if_missing \
  python3 uv pipx vim neovim \
  golang golangci-lint protobuf-compiler \
  golang-google-protobuf golang-google-grpc graphviz \
  java-25-openjdk-devel \
  ruby ruby-devel rubygems \
  gcc gcc-c++ make openssl-devel pkgconf-pkg-config rustup
ensure_fedora_nodejs

git config --global color.ui auto
git config --global core.editor "nvim"

ensure_npm_user_prefix "$HOME/.local"
npm config set fund false

if ! command -v bundle >/dev/null 2>&1; then
  gem install --user-install bundler
fi

if [ ! -x "$HOME/.cargo/bin/cargo" ]; then
  rustup-init -y --no-modify-path
fi
# shellcheck disable=SC2016
append_line_if_missing "$HOME/.zshrc" \
  '[ -f "$HOME/.cargo/env" ] && source "$HOME/.cargo/env"'


# =============================================================================
# 12. TESTING, API DEBUGGING & COLLABORATION
# =============================================================================
log "=== 12. TESTING, API DEBUGGING & COLLABORATION ==="
dnf_install_if_missing httpie
install_locked_tool "$LOCKFILE" k6 grpcurl

flatpak_user_install_if_missing flathub \
  rest.insomnia.Insomnia \
  com.slack.Slack \
  us.zoom.Zoom \
  org.telegram.desktop

log "Fedora workstation setup complete!"
log "Next scripts: ./2_config_zsh.sh, ./3_config_nvim.sh, ./4_config_vscode.sh, ./5_ai_tools.sh"
