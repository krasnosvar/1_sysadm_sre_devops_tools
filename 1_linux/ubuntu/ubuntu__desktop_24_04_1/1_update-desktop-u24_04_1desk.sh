#!/usr/bin/env bash
set -euo pipefail

# =============================================================================
# UBUNTU x86_64 WORKSTATION SETUP (IDEMPOTENT, ROOTLESS-FIRST BY APP TYPE)
# =============================================================================
# Safe to re-run at any time: every step checks existing packages, Flatpaks,
# and SHA-256 locked binary hashes before acting. Root (`sudo apt-get`) is
# used ONLY for base OS packages, virtualization, network tools, and container
# runtimes. GUI apps (`flatpak --user`), pinned release CLIs (`~/.local/bin`
# via ../../fedora/tools.lock + SHA-256), and Python DB CLIs (`pipx`) install
# in $HOME without root or classic snaps.
#
# CONTENTS:
#   01. BASE OS & SANDBOXES       - apt update, trash-cli, Flathub user sandbox
#   02. SYSTEM UTILITIES          - modern CLI, monitoring, tracing, backups
#   03. DESKTOP APPS              - office, media, graphics, notes, IDEs, chat
#   04. VIRTUALIZATION            - libvirt / KVM / QEMU
#   05. SECURITY                  - KeePassXC (user Flatpak)
#   06. BROWSERS                  - Brave (user Flatpak)
#   07. NETWORK & VPN             - diagnostics, OpenVPN, WireGuard, Remmina
#   08. DATABASE TOOLS            - psql/mysql/sqlite, pgcli/mycli/litecli, GUI
#   09. DEVOPS, CONTAINERS & CLOUD - Docker + Podman, tools.lock CLIs, Krew
#   10. PROGRAMMING LANGUAGES     - Python/pipx, Go, Node.js (user npm), build
# =============================================================================

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
LOCKFILE="$SCRIPT_DIR/../../fedora/tools.lock"
INSTALL_BIN_DIR="${INSTALL_BIN_DIR:-$HOME/.local/bin}"

dry_run=0
unavailable_pkgs=()

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: 1_update-desktop-u24_04_1desk.sh [--dry-run] [--help]

Idempotent Ubuntu 24.04+ (x86_64) workstation setup. Runs all categories
when invoked with no flags.

Options:
  --dry-run   Print planned commands without modifying the system
  -h, --help  Show this help message and exit
EOF
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=1 ;;
    -h|--help) usage; exit 0 ;;
    *)
      printf 'Unknown option: %s\n' "$arg" >&2
      usage >&2
      exit 2
      ;;
  esac
done

run() {
  if [ "$dry_run" -eq 1 ]; then
    printf '+'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

require_not_root() {
  [ "${EUID:-$(id -u)}" -ne 0 ] \
    || die "Run as your normal user; privileged steps call sudo explicitly."
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 \
    || die "Required command not found: $1"
}

require_ubuntu_x86_64() {
  local ubuntu_major

  [ "$(uname -m)" = "x86_64" ] \
    || die "This setup targets Ubuntu x86_64 only (found $(uname -m))."
  command -v apt-get >/dev/null 2>&1 \
    || die "apt-get not found. This script is intended for Ubuntu."

  # shellcheck disable=SC1091
  . /etc/os-release
  [ "${ID:-}" = "ubuntu" ] \
    || die "Ubuntu is required (found ${PRETTY_NAME:-unknown})."
  ubuntu_major="${VERSION_ID%%.*}"
  if ! [[ "$ubuntu_major" =~ ^[0-9]+$ ]] || [ "$ubuntu_major" -lt 24 ]; then
    die "Ubuntu 24.04 or newer is required (found ${VERSION_ID:-unknown})."
  fi
}

append_line_if_missing() {
  local file="$1"
  local line="$2"

  if [ "$dry_run" -eq 1 ]; then
    if [ -f "$file" ] && grep -qxF "$line" "$file"; then
      log "Line already present in $file: $line"
    else
      printf '+ append to %s: %s\n' "$file" "$line"
    fi
    return 0
  fi

  mkdir -p "$(dirname "$file")"
  touch "$file"
  if grep -qxF "$line" "$file"; then
    log "Line already present in $file: $line"
  else
    printf '%s\n' "$line" >> "$file"
    log "Appended to $file: $line"
  fi
}

ensure_local_bin_path() {
  local bin_dir="${1:-$INSTALL_BIN_DIR}"

  if [ "$dry_run" -eq 0 ]; then
    mkdir -p "$bin_dir"
  fi
  case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) export PATH="$bin_dir:$PATH" ;;
  esac
  # Keep HOME and PATH literal for future interactive zsh shells.
  # shellcheck disable=SC2016
  append_line_if_missing "$HOME/.zshrc" 'export PATH="$HOME/.local/bin:$PATH"'
}

apt_install_if_missing() {
  local missing=()
  local available=()
  local pkg

  for pkg in "$@"; do
    if dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null \
      | grep -qx 'installed'; then
      continue
    fi
    missing+=("$pkg")
  done

  if [ "${#missing[@]}" -eq 0 ]; then
    log "APT packages already installed: $*"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    run sudo apt-get install -y "${missing[@]}"
    return 0
  fi

  for pkg in "${missing[@]}"; do
    if apt-cache show "$pkg" >/dev/null 2>&1; then
      available+=("$pkg")
    else
      warn "Unavailable apt package (skipping): $pkg"
      unavailable_pkgs+=("apt:$pkg")
    fi
  done

  if [ "${#available[@]}" -gt 0 ]; then
    log "Installing APT packages: ${available[*]}"
    sudo apt-get install -y "${available[@]}"
  fi
}

flatpak_ensure_flathub_user() {
  if [ "$dry_run" -eq 1 ] && ! command -v flatpak >/dev/null 2>&1; then
    run flatpak remote-add --user --if-not-exists \
      flathub https://flathub.org/repo/flathub.flatpakrepo
    return 0
  fi
  require_cmd flatpak
  run flatpak remote-add --user --if-not-exists \
    flathub https://flathub.org/repo/flathub.flatpakrepo
}

# Restrict user Flatpaks from reading sensitive credential directories in
# $HOME by default.
flatpak_harden_user_overrides() {
  if [ "$dry_run" -eq 1 ] && ! command -v flatpak >/dev/null 2>&1; then
    # shellcheck disable=SC2016
    run flatpak override --user \
      '--nofilesystem=~/.ssh' \
      '--nofilesystem=~/.aws' \
      '--nofilesystem=~/.kube' \
      '--nofilesystem=~/.gnupg'
    return 0
  fi
  require_cmd flatpak
  log "Applying user Flatpak overrides (protecting SSH, AWS, Kube, GPG)"
  run flatpak override --user \
    '--nofilesystem=~/.ssh' \
    '--nofilesystem=~/.aws' \
    '--nofilesystem=~/.kube' \
    '--nofilesystem=~/.gnupg'
}

flatpak_user_install_if_missing() {
  local remote="$1"
  shift
  local app

  if [ "$dry_run" -eq 1 ] && ! command -v flatpak >/dev/null 2>&1; then
    for app in "$@"; do
      run flatpak install --user -y "$remote" "$app"
    done
    return 0
  fi

  require_cmd flatpak
  flatpak_ensure_flathub_user
  for app in "$@"; do
    if flatpak info --user "$app" >/dev/null 2>&1; then
      log "Flatpak already installed: $app"
    else
      log "Installing user Flatpak: $app"
      run flatpak install --user -y "$remote" "$app"
    fi
  done
}

verify_tools_lock_file() {
  local lockfile="$1"
  local lineno=0
  local count=0
  local line name version fmt member url sha extra

  [ -f "$lockfile" ] || die "Lockfile not found: $lockfile"

  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    case "$line" in
      ""|\#*) continue ;;
    esac
    IFS='|' read -r name version fmt member url sha extra <<< "$line"

    [ -z "${extra:-}" ] \
      || die "$lockfile:$lineno: unexpected extra fields for ${name:-row}"
    [ -n "$name" ] && [ -n "$version" ] && [ -n "$member" ] \
      || die "$lockfile:$lineno: empty required field"
    case "$fmt" in
      raw|targz|zip) ;;
      *) die "$lockfile:$lineno: unsupported format '$fmt' for $name" ;;
    esac
    case "$url" in
      https://*) ;;
      *) die "$lockfile:$lineno: non-HTTPS URL for $name" ;;
    esac
    [[ "$sha" =~ ^[0-9a-f]{64}$ ]] \
      || die "$lockfile:$lineno: invalid SHA-256 digest for $name"
    count=$((count + 1))
  done < "$lockfile"

  [ "$count" -gt 0 ] || die "$lockfile: lockfile contains zero tool entries"
  log "Verified lockfile syntax and hashes ($count tools): $lockfile"
}

install_verified_bin() {
  local name="$1"
  local version="$2"
  local fmt="$3"
  local member="$4"
  local url="$5"
  local sha256="$6"
  local state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/workstation-tools"
  local state_file="$state_dir/${name}.version"
  local target_bin="$INSTALL_BIN_DIR/$name"
  local tmp_dir archive extracted

  [[ "$sha256" =~ ^[0-9a-f]{64}$ ]] \
    || die "Invalid SHA-256 digest for $name ($version)"

  if [ -x "$target_bin" ] \
    && [ -f "$state_file" ] \
    && [ "$(cat "$state_file" 2>/dev/null || true)" = "${version}:${sha256}" ]; then
    log "Locked binary already installed: $name ($version)"
    return 0
  fi

  if [ "$dry_run" -eq 1 ]; then
    printf '+ install_verified_bin %s (%s) -> %s\n' \
      "$name" "$version" "$target_bin"
    return 0
  fi

  require_cmd curl
  require_cmd sha256sum
  mkdir -p "$INSTALL_BIN_DIR" "$state_dir"

  tmp_dir="$(mktemp -d)"
  archive="$tmp_dir/artifact"
  log "Downloading $name ($version) -> $target_bin"
  if ! curl --proto '=https' --tlsv1.2 -fsSL "$url" -o "$archive"; then
    rm -rf "$tmp_dir"
    die "Download failed for $name: $url"
  fi

  if ! printf '%s  %s\n' "$sha256" "$archive" \
    | sha256sum --check --strict >/dev/null 2>&1; then
    rm -rf "$tmp_dir"
    die "SHA-256 verification FAILED for $name ($url)"
  fi

  case "$fmt" in
    raw)
      extracted="$archive"
      ;;
    targz)
      require_cmd tar
      mkdir -p "$tmp_dir/extract"
      if ! tar -xzf "$archive" -C "$tmp_dir/extract" "$member"; then
        rm -rf "$tmp_dir"
        die "Failed to extract '$member' from tar.gz for $name"
      fi
      extracted="$tmp_dir/extract/${member#./}"
      ;;
    zip)
      require_cmd unzip
      mkdir -p "$tmp_dir/extract"
      if ! unzip -q "$archive" "$member" -d "$tmp_dir/extract"; then
        rm -rf "$tmp_dir"
        die "Failed to extract '$member' from zip for $name"
      fi
      extracted="$tmp_dir/extract/${member#./}"
      ;;
    *)
      rm -rf "$tmp_dir"
      die "Unsupported archive format '$fmt' for $name"
      ;;
  esac

  if [ ! -f "$extracted" ]; then
    rm -rf "$tmp_dir"
    die "Extracted binary not found for $name: $extracted"
  fi

  install -m 0755 "$extracted" "$target_bin"
  printf '%s:%s\n' "$version" "$sha256" > "$state_file"
  rm -rf "$tmp_dir"
  log "Installed verified binary: $target_bin ($version)"
}

install_locked_tool() {
  local lockfile="$1"
  shift
  local requested found line name version fmt member url sha

  [ -f "$lockfile" ] || die "Lockfile not found: $lockfile"
  ensure_local_bin_path "$INSTALL_BIN_DIR"

  for requested in "$@"; do
    found=0
    while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in
        ""|\#*) continue ;;
      esac
      IFS='|' read -r name version fmt member url sha _ <<< "$line"
      if [ "$name" = "$requested" ]; then
        found=1
        install_verified_bin "$name" "$version" "$fmt" "$member" "$url" "$sha"
        break
      fi
    done < "$lockfile"

    [ "$found" -eq 1 ] || die "Tool '$requested' not found in $lockfile"
  done
}

install_krew_plugins() {
  local krew_bin="$INSTALL_BIN_DIR/krew"
  local krew_root="${KREW_ROOT:-$HOME/.krew}"
  local plugin

  # Keep KREW_ROOT and HOME literal for future interactive zsh shells.
  # shellcheck disable=SC2016
  append_line_if_missing "$HOME/.zshrc" \
    'export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"'
  export PATH="$krew_root/bin:$PATH"

  if [ "$dry_run" -eq 1 ]; then
    if [ ! -x "$krew_root/bin/kubectl-krew" ]; then
      run env "KREW_ROOT=$krew_root" "$krew_bin" install krew
    fi
    for plugin in "$@"; do
      if command -v kubectl >/dev/null 2>&1 \
        && kubectl krew list 2>/dev/null | grep -qx "$plugin"; then
        log "Krew plugin already installed: $plugin"
      else
        run kubectl krew install "$plugin"
      fi
    done
    return 0
  fi

  if [ ! -x "$krew_root/bin/kubectl-krew" ]; then
    log "Bootstrapping Krew in $krew_root"
    KREW_ROOT="$krew_root" "$krew_bin" install krew
  fi

  for plugin in "$@"; do
    if kubectl krew list 2>/dev/null | grep -qx "$plugin"; then
      log "Krew plugin already installed: $plugin"
    else
      log "Installing Krew plugin: $plugin"
      kubectl krew install "$plugin"
    fi
  done
}

pipx_install_or_upgrade() {
  local package="$1"
  local binary="${2:-$1}"

  ensure_local_bin_path "$INSTALL_BIN_DIR"
  if [ "$dry_run" -eq 1 ] && ! command -v pipx >/dev/null 2>&1; then
    if [ -x "$INSTALL_BIN_DIR/$binary" ]; then
      log "pipx CLI already installed: $binary"
    else
      run pipx install "$package"
    fi
    return 0
  fi

  require_cmd pipx
  if [ -x "$INSTALL_BIN_DIR/$binary" ] \
    || pipx list --short 2>/dev/null | awk '{print $1}' | grep -qx "$package"; then
    log "Upgrading pipx package: $package"
    run pipx upgrade "$package" || true
  else
    log "Installing pipx package: $package"
    run pipx install "$package"
  fi
}

ensure_npm_user_prefix() {
  local prefix="${1:-$HOME/.local}"

  if [ "$dry_run" -eq 1 ] && ! command -v npm >/dev/null 2>&1; then
    run npm config set prefix "$prefix"
    run npm config set fund false
    return 0
  fi

  require_cmd npm
  if [ "$dry_run" -eq 0 ]; then
    mkdir -p "$prefix/bin" "$prefix/lib"
  fi
  if [ "$(npm config get prefix 2>/dev/null || true)" != "$prefix" ]; then
    run npm config set prefix "$prefix"
  fi
  run npm config set fund false
  case ":$PATH:" in
    *":$prefix/bin:"*) ;;
    *) export PATH="$prefix/bin:$PATH" ;;
  esac
}

require_not_root
require_ubuntu_x86_64
verify_tools_lock_file "$LOCKFILE"


# =============================================================================
# 01. BASE OS & SANDBOXES
# =============================================================================
log "=== 01. BASE OS & SANDBOXES ==="
run sudo apt-get update
run sudo apt-get upgrade -y

apt_install_if_missing \
  ca-certificates curl wget gnupg unzip tar git trash-cli flatpak

ensure_local_bin_path "$INSTALL_BIN_DIR"
flatpak_ensure_flathub_user
flatpak_harden_user_overrides


# =============================================================================
# 02. SYSTEM UTILITIES
# =============================================================================
log "=== 02. SYSTEM UTILITIES ==="
apt_install_if_missing \
  htop btop atop iotop iftop nethogs \
  lsof strace smartmontools lm-sensors \
  fd-find ripgrep direnv tree screen tmux \
  fzf bat eza ncdu zoxide \
  pv pigz moreutils \
  rsync rclone restic borgbackup


# =============================================================================
# 03. DESKTOP APPS
# =============================================================================
log "=== 03. DESKTOP APPS ==="
flatpak_user_install_if_missing flathub \
  org.libreoffice.LibreOffice \
  org.gimp.GIMP \
  org.inkscape.Inkscape \
  org.videolan.VLC \
  org.flameshot.Flameshot \
  md.obsidian.Obsidian \
  com.vscodium.codium \
  com.visualstudio.code \
  us.zoom.Zoom \
  com.slack.Slack \
  org.telegram.desktop


# =============================================================================
# 04. VIRTUALIZATION
# =============================================================================
log "=== 04. VIRTUALIZATION ==="
# Prefer user-mode qemu:///session where possible.
# xorriso/genisoimage is required by OpenTofu/Terraform libvirt cloud-init.
apt_install_if_missing \
  qemu-kvm libvirt-daemon-system libvirt-clients virtinst virt-manager xorriso


# =============================================================================
# 05. SECURITY
# =============================================================================
log "=== 05. SECURITY ==="
flatpak_user_install_if_missing flathub org.keepassxc.KeePassXC


# =============================================================================
# 06. BROWSERS
# =============================================================================
log "=== 06. BROWSERS ==="
flatpak_user_install_if_missing flathub com.brave.Browser


# =============================================================================
# 07. NETWORK & VPN
# =============================================================================
log "=== 07. NETWORK & VPN ==="
apt_install_if_missing \
  arp-scan mtr-tiny wireshark tshark traceroute arping sngrep \
  nmap ncat iperf3 tcpdump whois dnsutils telnet socat \
  ethtool iproute2 iw wavemon sshpass ldap-utils \
  sshuttle openvpn network-manager-openvpn \
  openconnect network-manager-openconnect \
  wireguard-tools openfortivpn

flatpak_user_install_if_missing flathub org.remmina.Remmina


# =============================================================================
# 08. DATABASE TOOLS
# =============================================================================
log "=== 08. DATABASE TOOLS ==="
apt_install_if_missing \
  postgresql-client mariadb-client sqlite3 redis-tools python3-venv pipx

pipx_install_or_upgrade pgcli pgcli
pipx_install_or_upgrade mycli mycli
pipx_install_or_upgrade litecli litecli

flatpak_user_install_if_missing flathub io.dbeaver.DBeaverCommunity


# =============================================================================
# 09. DEVOPS, CONTAINERS & CLOUD
# =============================================================================
log "=== 09. DEVOPS, CONTAINERS & CLOUD ==="
# Keep docker.io + docker-compose-v2 alongside podman (without podman-docker
# so /usr/bin/docker and container sockets never conflict).
apt_install_if_missing \
  docker.io docker-compose-v2 podman skopeo jq age ansible yamllint httpie

if command -v systemctl >/dev/null 2>&1 \
  && systemctl list-unit-files docker.service >/dev/null 2>&1; then
  if ! systemctl is-active --quiet docker; then
    run sudo systemctl enable --now docker
  fi
fi

if getent group docker >/dev/null 2>&1 \
  && ! id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -qx 'docker'; then
  run sudo usermod -aG docker "$USER"
fi

if command -v podman >/dev/null 2>&1 \
  && command -v systemctl >/dev/null 2>&1 \
  && systemctl --user show-environment >/dev/null 2>&1; then
  if ! systemctl --user is-active --quiet podman.socket; then
    log "Enabling rootless podman.socket alongside Docker"
    run systemctl --user enable --now podman.socket
  fi
fi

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
  sops \
  helmfile \
  istioctl \
  grpcurl \
  k6

install_krew_plugins neat tree topology who-can ctx ns sudo view-allocations

if command -v helm >/dev/null 2>&1; then
  log "Helm already installed: $(command -v helm)"
else
  warn "helm not found; install from https://helm.sh/docs/intro/install/"
  warn "Avoid snap --classic for helm."
fi

flatpak_user_install_if_missing flathub rest.insomnia.Insomnia


# =============================================================================
# 10. PROGRAMMING LANGUAGES
# =============================================================================
log "=== 10. PROGRAMMING LANGUAGES ==="
apt_install_if_missing \
  python3 python3-venv python3-pip pipx golang-go nodejs npm \
  shellcheck make gcc g++ pkg-config libssl-dev

run git config --global color.ui auto
run git config --global core.editor "nvim"
ensure_npm_user_prefix "$HOME/.local"

if [ "${#unavailable_pkgs[@]}" -gt 0 ]; then
  warn "Completed with skipped unavailable items: ${unavailable_pkgs[*]}"
fi

log "Ubuntu workstation setup complete!"
log "Next scripts: ./2_config_zsh.sh, ./3_config_nvim.sh, ./4_check_security.sh"
