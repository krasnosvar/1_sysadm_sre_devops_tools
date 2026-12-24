#!/usr/bin/env bash

# Shared idempotent helpers for Fedora x86_64 workstation setup scripts.
# Source this file after `set -euo pipefail`.

INSTALL_BIN_DIR="${INSTALL_BIN_DIR:-$HOME/.local/bin}"

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

require_fedora_x86_64() {
  require_fedora
  [ "$(uname -m)" = "x86_64" ] \
    || die "This setup targets Fedora x86_64 only (found $(uname -m))."
}

require_fedora() {
  command -v dnf >/dev/null 2>&1 \
    || die "dnf not found. This script is intended for Fedora."
}

require_not_root() {
  [ "${EUID:-$(id -u)}" -ne 0 ] \
    || die "Run as your normal user; privileged steps call sudo explicitly."
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 \
    || die "Required command not found: $1"
}

ensure_local_bin_path() {
  local bin_dir="${1:-$INSTALL_BIN_DIR}"

  mkdir -p "$bin_dir"
  case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) export PATH="$bin_dir:$PATH" ;;
  esac
  # Keep HOME and PATH literal for future interactive shells.
  # shellcheck disable=SC2016
  append_line_if_missing "$HOME/.zshrc" 'export PATH="$HOME/.local/bin:$PATH"'
}

# Download the complete installer before execution. This avoids executing a
# truncated response and leaves one auditable trust boundary: the documented
# upstream HTTPS URL. Prefer a signed distro package or SHA-256 locked binary
# in tools.lock whenever one is available.
run_https_bash_installer() {
  local as_root=0
  local url
  local installer
  local status=0

  if [ "${1:-}" = "--sudo" ]; then
    as_root=1
    shift
  fi
  url="$1"
  shift
  installer="$(mktemp)"
  if ! curl --proto '=https' --tlsv1.2 -fsSL "$url" -o "$installer"; then
    rm -f "$installer"
    die "Failed to download installer: $url"
  fi
  chmod 0700 "$installer"
  if [ "$as_root" -eq 1 ]; then
    sudo /bin/bash "$installer" "$@" || status=$?
  else
    /bin/bash "$installer" "$@" || status=$?
  fi
  rm -f "$installer"
  return "$status"
}

dnf_install() {
  require_fedora
  sudo dnf install -y "$@"
}

dnf_install_if_missing() {
  local missing=()
  local pkg

  require_fedora
  for pkg in "$@"; do
    if ! rpm -q "$pkg" >/dev/null 2>&1; then
      missing+=("$pkg")
    fi
  done

  if [ "${#missing[@]}" -gt 0 ]; then
    log "Installing RPM packages: ${missing[*]}"
    sudo dnf install -y "${missing[@]}"
  else
    log "RPM packages already installed: $*"
  fi
}

enable_rpmfusion_if_missing() {
  local fedora_ver="$1"

  if rpm -q rpmfusion-free-release rpmfusion-nonfree-release \
    >/dev/null 2>&1; then
    log "RPM Fusion Free & Nonfree already enabled"
    return 0
  fi
  log "Enabling signed RPM Fusion Free & Nonfree repositories"
  sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora_ver}.noarch.rpm" \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora_ver}.noarch.rpm"
}

ensure_fedora_nodejs() {
  if command -v node >/dev/null 2>&1 && command -v npm >/dev/null 2>&1; then
    log "Node.js and npm already available: $(command -v node)"
    return 0
  fi
  require_fedora
  if dnf info -C nodejs24-bin >/dev/null 2>&1 \
    || dnf info nodejs24-bin >/dev/null 2>&1; then
    dnf_install_if_missing nodejs24-bin nodejs24-npm-bin
  else
    dnf_install_if_missing nodejs npm
  fi
}

install_docker_ce_if_missing() {
  require_fedora
  if [ ! -f /etc/yum.repos.d/docker-ce.repo ]; then
    log "Adding signed Docker CE repository for Fedora"
    sudo dnf config-manager addrepo \
      --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
  fi

  dnf_install_if_missing \
    docker-ce docker-ce-cli containerd.io \
    docker-buildx-plugin docker-compose-plugin docker-ce-rootless-extras

  if ! systemctl is-active --quiet docker; then
    sudo systemctl enable --now docker
  fi
  if ! id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -qx 'docker'; then
    sudo usermod -a -G docker "$USER"
  fi
}

enable_user_podman_socket() {
  if command -v podman >/dev/null 2>&1 \
    && command -v systemctl >/dev/null 2>&1 \
    && systemctl --user show-environment >/dev/null 2>&1; then
    if ! systemctl --user is-active --quiet podman.socket; then
      log "Enabling rootless podman.socket alongside Docker CE"
      systemctl --user enable --now podman.socket
    fi
  fi
}

flatpak_ensure_flathub_user() {
  require_cmd flatpak
  flatpak remote-add --user --if-not-exists \
    flathub https://flathub.org/repo/flathub.flatpakrepo
}

# Restrict user Flatpaks from reading sensitive credential directories in
# $HOME by default.
flatpak_harden_user_overrides() {
  require_cmd flatpak
  log "Applying user Flatpak overrides (protecting SSH, cloud, GPG keys)"
  flatpak override --user \
    '--nofilesystem=~/.ssh' \
    '--nofilesystem=~/.aws' \
    '--nofilesystem=~/.kube' \
    '--nofilesystem=~/.gnupg'
}

flatpak_user_install_if_missing() {
  local remote="$1"
  shift
  local app

  require_cmd flatpak
  flatpak_ensure_flathub_user
  for app in "$@"; do
    if flatpak info --user "$app" >/dev/null 2>&1; then
      log "Flatpak already installed: $app"
    else
      log "Installing user Flatpak: $app"
      flatpak install --user -y "$remote" "$app"
    fi
  done
}

write_file_if_changed() {
  local target="$1"
  local mode="${2:-0644}"
  local tmp

  tmp="$(mktemp)"
  cat > "$tmp"

  if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
    chmod "$mode" "$target"
    rm -f "$tmp"
    log "Unchanged: $target"
    return 0
  fi

  mkdir -p "$(dirname "$target")"
  install -m "$mode" "$tmp" "$target"
  rm -f "$tmp"
  log "Written: $target"
}

sudo_write_file_if_changed() {
  local target="$1"
  local mode="${2:-0644}"
  local tmp

  tmp="$(mktemp)"
  cat > "$tmp"

  if sudo test -f "$target" && sudo cmp -s "$tmp" "$target"; then
    rm -f "$tmp"
    log "Unchanged: $target"
    return 0
  fi

  sudo install -D -m "$mode" "$tmp" "$target"
  rm -f "$tmp"
  log "Written: $target"
}

append_line_if_missing() {
  local file="$1"
  local line="$2"

  mkdir -p "$(dirname "$file")"
  touch "$file"
  if grep -qxF "$line" "$file"; then
    log "Line already present in $file: $line"
  else
    printf '%s\n' "$line" >> "$file"
    log "Appended to $file: $line"
  fi
}

git_clone_or_update() {
  local repo="$1"
  local dest="$2"

  if [ -d "$dest/.git" ]; then
    log "Updating git repo: $dest"
    git -C "$dest" pull --ff-only
  elif [ -e "$dest" ]; then
    warn "Path exists and is not a git repo, skipping clone: $dest"
  else
    log "Cloning $repo -> $dest"
    git clone --depth=1 "$repo" "$dest"
  fi
}

install_user_font() {
  local src="$1"
  local font_dir="$HOME/.local/share/fonts"
  local dest

  [ -f "$src" ] || die "Font file not found: $src"
  dest="$font_dir/$(basename "$src")"

  if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
    log "User font already installed: $dest"
    return 0
  fi

  mkdir -p "$font_dir"
  install -m 0644 "$src" "$dest"
  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$font_dir"
  fi
  log "Installed user font: $dest"
}

ensure_npm_user_prefix() {
  local prefix="${1:-$HOME/.local}"

  mkdir -p "$prefix/bin" "$prefix/lib"
  if [ "$(npm config get prefix 2>/dev/null || true)" != "$prefix" ]; then
    npm config set prefix "$prefix"
  fi
  case ":$PATH:" in
    *":$prefix/bin:"*) ;;
    *) export PATH="$prefix/bin:$PATH" ;;
  esac
}

npm_global_install_or_update() {
  local package="$1"
  local binary="${2:-}"

  require_cmd npm
  ensure_npm_user_prefix "$HOME/.local"

  if [ -n "$binary" ] && command -v "$binary" >/dev/null 2>&1; then
    log "Updating npm global package: $package"
  else
    log "Installing npm global package: $package"
  fi
  npm install -g "$package"
}

pipx_install_or_upgrade() {
  local package="$1"
  local binary="${2:-}"

  require_cmd pipx
  ensure_local_bin_path "$HOME/.local/bin"

  if [ -n "$binary" ] && command -v "$binary" >/dev/null 2>&1; then
    log "Upgrading pipx package: $package"
    pipx upgrade "$package" || pipx install "$package"
  else
    log "Installing pipx package: $package"
    pipx install "$package"
  fi
}

uv_tool_install_if_missing() {
  local pkg
  ensure_local_bin_path "$HOME/.local/bin"

  for pkg in "$@"; do
    if [ -x "$HOME/.local/bin/$pkg" ]; then
      log "Python CLI already installed: $pkg"
    elif command -v uv >/dev/null 2>&1; then
      log "Installing Python CLI via uv tool: $pkg"
      uv tool install "$pkg"
    else
      pipx_install_or_upgrade "$pkg" "$pkg"
    fi
  done
}

install_go_tool_if_missing() {
  local binary="$1"
  local target="$2"

  ensure_local_bin_path "$INSTALL_BIN_DIR"
  if [ -x "$INSTALL_BIN_DIR/$binary" ]; then
    log "Go CLI already installed: $INSTALL_BIN_DIR/$binary"
    return 0
  fi
  require_cmd go
  log "Installing Go CLI into $INSTALL_BIN_DIR: $target"
  GOBIN="$INSTALL_BIN_DIR" go install "$target"
}

# ---------------------------------------------------------------------------
# Verified user-space CLI binary installation (tools.lock + SHA-256)
# ---------------------------------------------------------------------------
# Minimal dependency-free Bash implementation for Fedora x86_64: downloads a
# pinned HTTPS release artifact into a temporary directory, verifies its
# 64-hex SHA-256 digest before unpacking or marking it executable, and places
# the binary in ~/.local/bin without root privileges.
#
# Alternative: if you want a dedicated declarative CLI manager with built-in
# Cosign signature verification, GitHub Artifact Attestations, SLSA provenance
# checks, and per-project version pinning (`aqua.yaml`), consider Aqua:
#   https://aquaproj.github.io/
# ---------------------------------------------------------------------------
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

  [ -f "$extracted" ] || {
    rm -rf "$tmp_dir"
    die "Extracted binary not found for $name: $extracted"
  }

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
      IFS='|' read -r name version fmt member url sha <<< "$line"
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

  # shellcheck disable=SC2016
  append_line_if_missing "$HOME/.zshrc" \
    'export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"'
  export PATH="$krew_root/bin:$PATH"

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

install_helm_plugins() {
  local secrets_ver="$1"
  local diff_ver="$2"

  require_cmd helm
  if ! helm plugin list 2>/dev/null | awk '{print $1}' | grep -qx 'secrets'; then
    helm plugin install https://github.com/jkroepke/helm-secrets \
      --version "$secrets_ver"
  else
    log "Helm plugin already installed: secrets"
  fi
  if ! helm plugin list 2>/dev/null | awk '{print $1}' | grep -qx 'diff'; then
    helm plugin install https://github.com/databus23/helm-diff \
      --version "$diff_ver"
  else
    log "Helm plugin already installed: diff"
  fi
}

install_v2rayn_user() {
  local version="$1"
  local expected_fpr="$2"
  local zip_name="v2rayN-linux-64.zip"
  local app_dir="$HOME/Applications/v2rayN"
  local marker="$app_dir/.installed-version"
  local base_url="https://github.com/2dust/v2rayN/releases/download/${version}"
  local tmp_dir imported_fpr cmd

  if [ -x "$app_dir/v2rayN" ] \
    && [ "$(cat "$marker" 2>/dev/null || true)" = "$version" ]; then
    log "v2rayN $version already installed in $app_dir"
    return 0
  fi

  for cmd in curl gpg unzip; do
    require_cmd "$cmd"
  done

  tmp_dir="$(mktemp -d)"
  curl --proto '=https' --tlsv1.2 -fsSL \
    -o "$tmp_dir/$zip_name" "$base_url/$zip_name"
  curl --proto '=https' --tlsv1.2 -fsSL \
    -o "$tmp_dir/$zip_name.sig" "$base_url/$zip_name.sig"
  curl --proto '=https' --tlsv1.2 -fsSL \
    -o "$tmp_dir/v2rayN-public-key.asc" "$base_url/v2rayN-public-key.asc"

  imported_fpr="$(
    gpg --show-keys --with-colons "$tmp_dir/v2rayN-public-key.asc" 2>/dev/null \
      | awk -F: '$1 == "fpr" { print $10; exit }'
  )"
  if [ "$imported_fpr" != "$expected_fpr" ]; then
    rm -rf "$tmp_dir"
    die "v2rayN signing key fingerprint mismatch: got '${imported_fpr:-none}'"
  fi

  if ! (
    export GNUPGHOME="$tmp_dir/gnupg"
    mkdir -m 0700 -p "$GNUPGHOME"
    gpg -q --import "$tmp_dir/v2rayN-public-key.asc"
    gpg --verify "$tmp_dir/$zip_name.sig" "$tmp_dir/$zip_name"
  ); then
    rm -rf "$tmp_dir"
    die "v2rayN detached PGP signature verification FAILED"
  fi

  mkdir -p "$HOME/Applications" "$HOME/.local/share/applications"
  unzip -q -o "$tmp_dir/$zip_name" -d "$tmp_dir/unpacked"
  rm -rf "$app_dir"
  if [ -d "$tmp_dir/unpacked/v2rayN-linux-64" ]; then
    mv "$tmp_dir/unpacked/v2rayN-linux-64" "$app_dir"
  else
    mv "$tmp_dir/unpacked" "$app_dir"
  fi
  chmod 0755 "$app_dir/v2rayN" 2>/dev/null || true
  printf '%s\n' "$version" > "$marker"
  rm -rf "$tmp_dir"

  write_file_if_changed "$HOME/.local/share/applications/v2rayn.desktop" <<EOF
[Desktop Entry]
Name=v2rayN
Comment=User-space proxy client (Xray / sing-box)
Exec=$app_dir/v2rayN
Type=Application
Categories=Network;Security;
Terminal=false
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
  log "Installed rootless v2rayN $version in $app_dir"
}

configure_ai_ide_rpm_repos() {
  require_fedora

  sudo_write_file_if_changed /etc/yum.repos.d/cursor.repo <<'EOF'
[cursor]
name=Cursor
baseurl=https://downloads.cursor.com/yumrepo
enabled=1
gpgcheck=1
gpgkey=https://downloads.cursor.com/keys/anysphere.asc
repo_gpgcheck=1
EOF

  sudo rpm --import \
    https://windsurf-stable.codeiumdata.com/wVxQEIWkwPUEAGf3/yum/RPM-GPG-KEY-windsurf \
    || die "Windsurf signing key import failed"
  sudo_write_file_if_changed /etc/yum.repos.d/windsurf.repo <<'EOF'
[windsurf]
name=Windsurf Repository
baseurl=https://windsurf-stable.codeiumdata.com/wVxQEIWkwPUEAGf3/yum/repo/
enabled=1
autorefresh=1
gpgcheck=1
gpgkey=https://windsurf-stable.codeiumdata.com/wVxQEIWkwPUEAGf3/yum/RPM-GPG-KEY-windsurf
EOF
}

install_antigravity_app_user() {
  local app_dir="$HOME/Applications"
  local appimage="$app_dir/Antigravity.AppImage"
  local marker="$app_dir/.antigravity-app-version"
  local icon_dir="$HOME/.local/share/icons/hicolor/512x512/apps"
  local icon_path="$icon_dir/antigravity-app.png"
  local releases_url="https://antigravity.google/api/releases.json"
  local dl_page="https://antigravity.google/download/?os=linux"
  local latest_ver app_url tmp_file work icon_src cmd

  for cmd in curl jq; do
    require_cmd "$cmd"
  done
  ensure_local_bin_path "$HOME/.local/bin"

  latest_ver="$(
    curl --proto '=https' --tlsv1.2 -fsSL "$releases_url" \
      | jq -r '.latest.hub.version // empty'
  )"

  if [ -x "$appimage" ] && [ -n "$latest_ver" ] \
    && [ "$(cat "$marker" 2>/dev/null || true)" = "$latest_ver" ]; then
    log "Antigravity App $latest_ver already installed in $appimage"
  else
    app_url="$(
      curl --proto '=https' --tlsv1.2 -fsSL "$dl_page" \
        | grep -oE \
          'https://[^"'\'' <>]+/linux-x64/Antigravity\.AppImage' \
        | head -1 || true
    )"
    [ -n "$app_url" ] \
      || die "Could not resolve Antigravity.AppImage URL from $dl_page"

    mkdir -p "$app_dir" "$icon_dir" "$HOME/.local/share/applications"
    tmp_file="$(mktemp)"
    log "Downloading Antigravity App (${latest_ver:-latest}) -> $appimage"
    if ! curl --proto '=https' --tlsv1.2 -fL "$app_url" -o "$tmp_file"; then
      rm -f "$tmp_file"
      die "Failed to download Antigravity App: $app_url"
    fi
    install -m 0755 "$tmp_file" "$appimage"
    rm -f "$tmp_file"
    [ -n "$latest_ver" ] && printf '%s\n' "$latest_ver" > "$marker"

    work="$(mktemp -d)"
    if (cd "$work" && "$appimage" --appimage-extract "usr/share/icons/*" \
      >/dev/null 2>&1); then
      icon_src="$(
        find "$work/squashfs-root" -type f -name 'antigravity-app.png' \
          2>/dev/null | head -1 || true
      )"
      if [ -n "$icon_src" ]; then
        install -m 0644 "$icon_src" "$icon_path"
      fi
    fi
    rm -rf "$work"
  fi

  ln -sfn "$appimage" "$HOME/.local/bin/antigravity-app"
  mkdir -p "$HOME/.local/share/applications"
  write_file_if_changed \
    "$HOME/.local/share/applications/antigravity-app.desktop" 0755 <<EOF
[Desktop Entry]
Version=1.0
Name=Antigravity App
GenericName=Agentic Desktop Application
Comment=Google Antigravity - Agentic Desktop Application
Exec=$appimage --no-sandbox --ozone-platform-hint=auto %U
Terminal=false
Type=Application
Icon=${icon_path}
StartupWMClass=antigravity-app
MimeType=x-scheme-handler/antigravity;
Categories=Development;IDE;
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
}

install_antigravity_ide_user() {
  local ide_dir="$HOME/Applications/antigravity-ide"
  local product_json="$ide_dir/resources/app/product.json"
  local releases_url="https://antigravity.google/api/releases.json"
  local dl_page="https://antigravity.google/download/?os=linux"
  local latest_ver current_ver tar_url tmp_dir unpacked cmd

  for cmd in curl jq tar; do
    require_cmd "$cmd"
  done
  ensure_local_bin_path "$HOME/.local/bin"

  latest_ver="$(
    curl --proto '=https' --tlsv1.2 -fsSL "$releases_url" \
      | jq -r '.latest.ide.version // empty'
  )"
  current_ver=""
  if [ -f "$product_json" ]; then
    current_ver="$(jq -r '.ideVersion // empty' "$product_json" 2>/dev/null \
      || true)"
  fi

  if [ -x "$ide_dir/bin/antigravity-ide" ] && [ -n "$latest_ver" ] \
    && [ "$current_ver" = "$latest_ver" ]; then
    log "Antigravity IDE $latest_ver already installed in $ide_dir"
  else
    tar_url="$(
      curl --proto '=https' --tlsv1.2 -fsSL "$dl_page" \
        | grep -oE \
          'https://[^"'\'' <>]+/linux-x64/Antigravity%20IDE\.tar\.gz' \
        | head -1 || true
    )"
    [ -n "$tar_url" ] \
      || die "Could not resolve Antigravity IDE tar.gz URL from $dl_page"

    tmp_dir="$(mktemp -d)"
    log "Downloading Antigravity IDE (${latest_ver:-latest}) -> $ide_dir"
    if ! curl --proto '=https' --tlsv1.2 -fL "$tar_url" \
      -o "$tmp_dir/ide.tar.gz"; then
      rm -rf "$tmp_dir"
      die "Failed to download Antigravity IDE: $tar_url"
    fi
    mkdir -p "$tmp_dir/extract" "$HOME/Applications"
    tar -xzf "$tmp_dir/ide.tar.gz" -C "$tmp_dir/extract"
    unpacked="$(
      find "$tmp_dir/extract" -mindepth 1 -maxdepth 1 -type d | head -1
    )"
    [ -n "$unpacked" ] || {
      rm -rf "$tmp_dir"
      die "Unexpected Antigravity IDE archive layout"
    }
    rm -rf "$ide_dir"
    mv "$unpacked" "$ide_dir"
    rm -rf "$tmp_dir"
  fi

  ln -sfn "$ide_dir/bin/antigravity-ide" "$HOME/.local/bin/antigravity-ide"
  mkdir -p "$HOME/.local/share/applications"
  write_file_if_changed \
    "$HOME/.local/share/applications/antigravity-ide.desktop" 0755 <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Antigravity IDE
Comment=Google Antigravity Agentic IDE
Exec=$ide_dir/antigravity-ide --no-sandbox --ozone-platform-hint=auto %U
Icon=$ide_dir/resources/app/resources/linux/code.png
Terminal=false
Categories=Development;IDE;
MimeType=text/plain;inode/directory;x-scheme-handler/antigravity-ide;
StartupWMClass=Antigravity
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
}
