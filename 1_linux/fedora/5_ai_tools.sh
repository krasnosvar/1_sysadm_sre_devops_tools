#!/usr/bin/env bash
set -euo pipefail

# AI Tools (Fedora)
# AI editors/IDEs, CLI agents, terminals and local LLM runners.
# Usage, plugin commands and hook trust: README.md (AI tools: after install).
# Safe to re-run: checks installed tools, installs user-space CLIs into
# ~/.local without root-owned npm directories, and supports --rootless mode.

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
# shellcheck source=lib_fedora_setup.sh
. "$SCRIPT_DIR/lib_fedora_setup.sh"

usage() {
  cat <<'EOF'
Usage: 5_ai_tools.sh [--status | --plugins-only | --help]
  No option       Install/update the full Fedora AI workstation setup.
  --status        Show CLI versions and installed plugins; do not install.
  --plugins-only  Install missing plugins for existing Codex, Claude and agy.
EOF
}

[ "$#" -le 1 ] || die "Use one mode only; see --help."
MODE="${1:-full}"
case "$MODE" in
  --help|-h) usage; exit 0 ;;
  full|--status|--plugins-only) ;;
  *) die "Unknown option: $MODE; see --help." ;;
esac

show_status() {
  local cli
  local status=0
  for cli in codex claude agy gemini qwen crush aider opencode goose lms; do
    if command -v "$cli" >/dev/null 2>&1; then
      log "$cli: $(command -v "$cli")"
      "$cli" --version || { warn "Could not read $cli version"; status=1; }
      case "$cli" in
        codex|claude|agy)
          "$cli" plugin list --json \
            || { warn "Could not list $cli plugins"; status=1; }
          ;;
      esac
    else
      warn "$cli: not installed"
    fi
  done
  return "$status"
}

install_plugins() {
  local dependency
  for dependency in codex claude agy git jq node; do
    require_cmd "$dependency"
  done
  # Install missing plugins only; preserve existing versions and disabled
  # state. Account integrations and browser extensions are configured
  # interactively in each client. Never store personal tokens in this script.
  # Ponytail: https://github.com/DietrichGebert/ponytail/blob/main/INSTALL.md
  log "Installing Codex plugins"
  CODEX_MARKETPLACES="$(codex plugin marketplace list --json)"
  printf '%s' "$CODEX_MARKETPLACES" \
    | jq -e '.marketplaces | type == "array"' >/dev/null
  if ! printf '%s' "$CODEX_MARKETPLACES" \
    | jq -e 'any(.marketplaces[]; .name == "ponytail")' >/dev/null; then
    codex plugin marketplace add DietrichGebert/ponytail
  fi
  CODEX_PLUGINS="$(codex plugin list --marketplace ponytail --json)"
  printf '%s' "$CODEX_PLUGINS" \
    | jq -e '.installed | type == "array"' >/dev/null
  if ! printf '%s' "$CODEX_PLUGINS" \
    | jq -e 'any(.installed[]; .pluginId == "ponytail@ponytail")' >/dev/null; then
    codex plugin add ponytail@ponytail
  fi

  # Use the app catalog; a local openai-curated copy may not expose skills.
  CODEX_SUPERPOWERS="$(codex plugin list --marketplace openai-curated-remote --json)"
  printf '%s' "$CODEX_SUPERPOWERS" \
    | jq -e '.installed | type == "array"' >/dev/null
  if ! printf '%s' "$CODEX_SUPERPOWERS" | jq -e \
    'any(.installed[]; .pluginId == "superpowers@openai-curated-remote")' \
    >/dev/null; then
    codex plugin add superpowers@openai-curated-remote
  fi

  log "Installing Claude Code plugins"
  CLAUDE_MARKETPLACES="$(claude plugin marketplace list --json)"
  printf '%s' "$CLAUDE_MARKETPLACES" | jq -e 'type == "array"' >/dev/null
  if ! printf '%s' "$CLAUDE_MARKETPLACES" \
    | jq -e 'any(.[]; .name == "ponytail")' >/dev/null; then
    claude plugin marketplace add DietrichGebert/ponytail --scope user
  fi
  if ! printf '%s' "$CLAUDE_MARKETPLACES" \
    | jq -e 'any(.[]; .name == "claude-plugins-official")' >/dev/null; then
    claude plugin marketplace add anthropics/claude-plugins-official --scope user
  fi
  CLAUDE_PLUGINS="$(claude plugin list --json)"
  printf '%s' "$CLAUDE_PLUGINS" | jq -e 'type == "array"' >/dev/null
  for plugin in \
    ponytail@ponytail \
    superpowers@claude-plugins-official \
    context7@claude-plugins-official \
    playwright@claude-plugins-official; do
    if ! printf '%s' "$CLAUDE_PLUGINS" | jq -e --arg id "$plugin" \
      'any(.[]; .id == $id and .scope == "user")' >/dev/null; then
      claude plugin install "$plugin" --scope user
    fi
  done

  log "Installing Antigravity CLI plugins"
  AGY_PLUGINS="$(agy plugin list --json)"
  printf '%s' "$AGY_PLUGINS" | jq -e 'type == "array"' >/dev/null
  if ! printf '%s' "$AGY_PLUGINS" \
    | jq -e 'any(.[]; .name == "ponytail")' >/dev/null; then
    agy plugin install https://github.com/DietrichGebert/ponytail
  fi

  if ! printf '%s' "$AGY_PLUGINS" \
    | jq -e 'any(.[]; .name == "superpowers")' >/dev/null; then
    agy plugin install https://github.com/obra/superpowers
  fi

  log "Plugin setup complete; restart agent sessions to discover new skills"
  log 'Codex: $ponytail:ponytail full; review: $ponytail:ponytail-review'
  log 'Codex automatic activation: inspect and trust Ponytail hooks via /hooks'
  log 'Claude: /ponytail:ponytail full; agy: /ponytail (see /skills)'
  log "Existing plugins were not updated, enabled or reconfigured"
}

if [ "$MODE" = --status ]; then
  show_status
  exit 0
fi
[ "$EUID" -ne 0 ] || die "Run as your normal user; package installation uses sudo."
if [ "$MODE" = --plugins-only ]; then
  install_plugins
  exit 0
fi

require_fedora_x86_64
log "Installing base dependencies from signed Fedora repositories"
dnf_install_if_missing curl ca-certificates gnupg2 git jq tar pipx uv python3
ensure_fedora_nodejs

log "Configuring signed AI editor RPM repositories (Cursor, Windsurf)"
configure_ai_ide_rpm_repos

log "Installing AI IDEs & Antigravity desktop apps"
dnf_status=0
sudo dnf check-update || dnf_status=$?
case "$dnf_status" in
  0|100) ;; # 100 means updates are available.
  *) die "dnf check-update failed (exit $dnf_status)" ;;
esac
dnf_install_if_missing cursor windsurf
install_antigravity_app_user
install_antigravity_ide_user

log "Configuring npm global installs for the current user"
ensure_npm_user_prefix "$HOME/.local"
ensure_local_bin_path "$HOME/.local/bin"

log "Installing or updating AI CLI agents in ~/.local"
npm_global_install_or_update @anthropic-ai/claude-code claude
npm_global_install_or_update @openai/codex codex
npm_global_install_or_update @google/gemini-cli gemini
npm_global_install_or_update @qwen-code/qwen-code qwen
npm_global_install_or_update @charmland/crush crush

# Antigravity IDE and the agy agent CLI are separate installations.
# https://antigravity.google/docs/getting-started?tab=cli
if command -v agy >/dev/null 2>&1; then
  log "agy already installed: $(command -v agy)"
else
  log "Installing Antigravity CLI"
  run_https_bash_installer https://antigravity.google/cli/install.sh
fi
require_cmd agy

install_plugins

uv_tool_install_if_missing aider-chat

if command -v opencode >/dev/null 2>&1; then
  log "opencode already installed: $(command -v opencode)"
else
  log "Installing opencode"
  run_https_bash_installer https://opencode.ai/install
fi
# shellcheck disable=SC2016
append_line_if_missing "$HOME/.zshrc" 'export PATH="$HOME/.opencode/bin:$PATH"'

if command -v goose >/dev/null 2>&1; then
  log "Updating goose CLI"
  goose update || die "goose update failed"
else
  log "Installing goose CLI (download-then-run, no pipe into bash)"
  CONFIGURE=false run_https_bash_installer \
    https://github.com/aaif-goose/goose/releases/download/stable/download_cli.sh
fi

log "Installing Warp terminal"
sudo rpm --import https://releases.warp.dev/linux/keys/warp.asc \
  || die "Warp signing key import failed"
sudo_write_file_if_changed /etc/yum.repos.d/warpdotdev.repo <<'EOF'
[warpdotdev]
name=warpdotdev
baseurl=https://releases.warp.dev/linux/rpm/stable
enabled=1
gpgcheck=1
gpgkey=https://releases.warp.dev/linux/keys/warp.asc
EOF
dnf_install_if_missing warp-terminal

log "Installing LM Studio CLI"
if command -v lms >/dev/null 2>&1; then
  log "lms already installed: $(command -v lms)"
else
  run_https_bash_installer https://lmstudio.ai/install.sh
fi
if command -v lms >/dev/null 2>&1; then
  lms bootstrap || die "LM Studio bootstrap failed"
else
  die "lms command is still unavailable after installer"
fi

log "Configuring LM Studio desktop entry if AppImage exists"
LMSTUDIO_APPIMAGE="$(
  find "$HOME/Downloads" -maxdepth 1 -type f \
    \( -iname 'LM-Studio-*.appimage' -o -iname 'LM-Studio-*.AppImage' \) \
    2>/dev/null | sort -r | head -1 || true
)"
if [ -n "$LMSTUDIO_APPIMAGE" ]; then
  APPDIR="$HOME/Applications"
  mkdir -p "$APPDIR" "$HOME/.local/share/applications"
  install -m 0755 "$LMSTUDIO_APPIMAGE" "$APPDIR/LM-Studio.appimage"

  ICON="application-x-executable"
  WORK="$(mktemp -d)"
  if (cd "$WORK" && "$APPDIR/LM-Studio.appimage" --appimage-extract \
    >/dev/null 2>&1); then
    ICONSRC="$(
      find "$WORK/squashfs-root" -maxdepth 3 -iname '*.png' 2>/dev/null \
        | sort | head -1 || true
    )"
    if [ -n "$ICONSRC" ]; then
      install -m 0644 "$ICONSRC" "$APPDIR/lm-studio.png"
      ICON="$APPDIR/lm-studio.png"
    fi
  fi
  rm -rf "$WORK"

  write_file_if_changed "$HOME/.local/share/applications/lm-studio.desktop" <<EOF
[Desktop Entry]
Name=LM Studio
Comment=Run local LLMs (GUI)
Exec=$APPDIR/LM-Studio.appimage %U
Icon=$ICON
Type=Application
Categories=Development;Utility;
Terminal=false
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
else
  warn "LM Studio AppImage not found in ~/Downloads; GUI installer skipped"
fi

log "Disabling LM Studio background local service"
LMS_SETTINGS="$HOME/.lmstudio/settings.json"
mkdir -p "$HOME/.lmstudio"
if [ -f "$LMS_SETTINGS" ]; then
  python3 - "$LMS_SETTINGS" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    cfg = json.load(f)
cfg["enableLocalService"] = False
with open(path, "w", encoding="utf-8") as f:
    json.dump(cfg, f, indent=2)
    f.write("\n")
PY
  log "Updated: $LMS_SETTINGS"
else
  write_file_if_changed "$LMS_SETTINGS" <<'EOF'
{
  "enableLocalService": false
}
EOF
fi

log "Removing obsolete OpenAgent launcher if present"
rm -f \
  "$HOME/.local/share/applications/openagent.desktop" \
  "$HOME/.local/share/openagent/openagent-app.sh"

log "Installing AnythingLLM Desktop AppImage into ~/Applications"
ANYTHINGLLM_DIR="$HOME/Applications"
ANYTHINGLLM_APPIMAGE="$ANYTHINGLLM_DIR/AnythingLLM.AppImage"
ANYTHINGLLM_API="https://api.github.com/repos/Mintplex-Labs/anything-llm/releases/latest"
ANYTHINGLLM_URL="$(
  curl --proto '=https' --tlsv1.2 -fsSL "$ANYTHINGLLM_API" \
    | jq -r '[.assets[] | select(.name | test("(?i)appimage$")) | .browser_download_url] | first // empty'
)"
if [ -n "$ANYTHINGLLM_URL" ] && [ "$ANYTHINGLLM_URL" != "null" ]; then
  mkdir -p "$ANYTHINGLLM_DIR" "$HOME/.local/share/applications"
  TMP_APPIMAGE="$(mktemp)"
  curl --proto '=https' --tlsv1.2 -fL "$ANYTHINGLLM_URL" -o "$TMP_APPIMAGE"
  install -m 0755 "$TMP_APPIMAGE" "$ANYTHINGLLM_APPIMAGE"
  rm -f "$TMP_APPIMAGE"

  ANYTHINGLLM_ICON="application-x-executable"
  WORK="$(mktemp -d)"
  if (cd "$WORK" && "$ANYTHINGLLM_APPIMAGE" --appimage-extract \
    >/dev/null 2>&1); then
    ICONSRC="$(
      find "$WORK/squashfs-root" -maxdepth 4 -iname '*.png' 2>/dev/null \
        | sort | head -1 || true
    )"
    if [ -n "$ICONSRC" ]; then
      install -m 0644 "$ICONSRC" "$ANYTHINGLLM_DIR/anythingllm.png"
      ANYTHINGLLM_ICON="$ANYTHINGLLM_DIR/anythingllm.png"
    fi
  fi
  rm -rf "$WORK"

  write_file_if_changed \
    "$HOME/.local/share/applications/anythingllm.desktop" <<EOF
[Desktop Entry]
Name=AnythingLLM
Comment=Local-first AI desktop app
Exec=$ANYTHINGLLM_APPIMAGE %U
Icon=$ANYTHINGLLM_ICON
Type=Application
Categories=Development;Utility;
Terminal=false
StartupWMClass=AnythingLLM
EOF
  update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
else
  warn "Could not find AnythingLLM Linux AppImage in latest GitHub release"
fi

log "AI tools setup complete"
log "Codex CLI: $(command -v codex 2>/dev/null || printf 'not found')"
codex --version
