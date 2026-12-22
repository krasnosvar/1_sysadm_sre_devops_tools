#!/usr/bin/env bash
set -euo pipefail

# Ubuntu idempotent Zsh + Oh My Zsh setup script.
# Installs zsh, powerline fonts, git, Oh My Zsh, autosuggestions, and
# syntax highlighting into $HOME without overwriting custom ~/.zshrc logic.

usage() {
  cat <<'EOF'
Usage: 2_config_zsh.sh [--help]

Idempotent Zsh, Oh My Zsh, plugins, and user PATH configuration.

Options:
  -h, --help  Show this help message and exit
EOF
}

if [ "$#" -gt 0 ]; then
  case "$1" in
    -h|--help) usage; exit 0 ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
fi

[ "${EUID:-$(id -u)}" -ne 0 ] \
  || { printf 'Run as your normal user, not root.\n' >&2; exit 1; }

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
omz="$HOME/.oh-my-zsh"
custom="${ZSH_CUSTOM:-$omz/custom}"

missing_pkgs=()
for pkg in zsh fonts-powerline git trash-cli; do
  if ! dpkg-query -W -f='${db:Status-Status}' "$pkg" 2>/dev/null \
    | grep -qx 'installed'; then
    missing_pkgs+=("$pkg")
  fi
done

if [ "${#missing_pkgs[@]}" -gt 0 ]; then
  sudo apt-get update
  sudo apt-get install -y "${missing_pkgs[@]}"
fi

clone_or_update() {
  local repo="$1"
  local destination="$2"

  if [ -d "$destination/.git" ]; then
    git -C "$destination" pull --ff-only
  elif [ -e "$destination" ]; then
    printf 'skip existing non-git path: %s\n' "$destination" >&2
  else
    git clone --depth=1 "$repo" "$destination"
  fi
}

clone_or_update https://github.com/ohmyzsh/ohmyzsh.git "$omz"
clone_or_update https://github.com/zsh-users/zsh-autosuggestions.git \
  "$custom/plugins/zsh-autosuggestions"
clone_or_update https://github.com/zsh-users/zsh-syntax-highlighting.git \
  "$custom/plugins/zsh-syntax-highlighting"

mkdir -p "$HOME/.config/sre-tools"
install -m 0644 "$script_dir/files/.zshrc" "$HOME/.config/sre-tools/zshrc"

touch "$HOME/.zshrc"
# Keep HOME literal: the interactive shell evaluates it on startup.
# shellcheck disable=SC2016
source_line='source "$HOME/.config/sre-tools/zshrc"'
if ! grep -qxF "$source_line" "$HOME/.zshrc"; then
  printf '%s\n' "$source_line" >> "$HOME/.zshrc"
fi

if command -v gsettings >/dev/null 2>&1 \
  && [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
  gsettings set org.gnome.desktop.interface \
    monospace-font-name 'Ubuntu Mono 13' || true
fi

zsh_path="$(command -v zsh)"
if [ "${SHELL:-}" != "$zsh_path" ]; then
  chsh -s "$zsh_path" || printf 'Run manually: chsh -s %s\n' "$zsh_path" >&2
fi

printf 'Zsh configuration complete. Open a new login shell to apply.\n'
