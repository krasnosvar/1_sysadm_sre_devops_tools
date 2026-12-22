#!/usr/bin/env zsh
set -euo pipefail

# Idempotent macOS workstation bootstrap. Package availability is checked by
# Homebrew at runtime because cask/formula names change independently.

SCRIPT_DIR="${0:A:h}"

PROFILE=""
DRY_RUN=0
CHECK_ONLY=0
FAILED_ITEMS=()

usage() {
  cat <<'EOF'
Usage: update-mac.zsh [PROFILE] [--dry-run]

Profiles (default: --all):
  --minimal   shell, Git, runtimes and core CLI utilities
  --devops    minimal + IaC, containers, Kubernetes, cloud, AI CLIs
  --desktop   minimal + desktop applications and browsers
  --all       minimal + devops + desktop (default when omitted)
  --check     read-only check of tools and sensitive file permissions

Examples:
  ./update-mac.zsh
  ./update-mac.zsh --devops --dry-run
  ./update-mac.zsh --check
EOF
}

for argument in "$@"; do
  case "$argument" in
    --minimal|--devops|--desktop|--all)
      [[ -z "$PROFILE" ]] || {
        print -u2 "choose exactly one profile"
        exit 2
      }
      PROFILE="${argument#--}"
      ;;
    --dry-run) DRY_RUN=1 ;;
    --check) CHECK_ONLY=1 ;;
    --help|-h) usage; exit 0 ;;
    *)
      print -u2 "unknown option: $argument"
      usage >&2
      exit 2
      ;;
  esac
done

[[ -z "$PROFILE" ]] && PROFILE="all"

run() {
  if (( DRY_RUN )); then
    print -r -- "+ ${(q)@}"
  else
    "$@"
  fi
}

append_line_if_missing() {
  local file=$1 line=$2
  run mkdir -p "${file:h}"
  if [[ -f "$file" ]] && grep -qxF "$line" "$file"; then
    return 0
  fi
  if (( DRY_RUN )); then
    print -r -- "+ append ${(q)line} to ${(q)file}"
  else
    print -r -- "$line" >> "$file"
  fi
}

get_file_mode() {
  local target=$1
  stat -f '%Lp' "$target" 2>/dev/null || stat -c '%a' "$target" 2>/dev/null
}

audit_mode() {
  local target=$1 expected=$2 actual
  if [[ ! -e "$target" ]]; then
    print "SKIP: $target (not present)"
    return 0
  fi
  actual="$(get_file_mode "$target" || true)"
  if [[ "$actual" == "$expected" ]]; then
    print "OK: $target (mode $actual)"
    return 0
  fi
  print -u2 "FAIL: $target has mode ${actual:-unknown} (expected $expected)"
  return 1
}

check_environment() {
  local failed=0
  if [[ "$(uname -s)" != Darwin ]]; then
    print -u2 "FAIL: this script requires macOS"
    failed=1
  fi
  if [[ -r "$SCRIPT_DIR/.zshrc_mac" ]]; then
    print "OK: $SCRIPT_DIR/.zshrc_mac"
  else
    print -u2 "FAIL: missing $SCRIPT_DIR/.zshrc_mac"
    failed=1
  fi
  if command -v brew >/dev/null 2>&1; then
    print "OK: Homebrew $(brew --version | head -n 1)"
  else
    print "WARN: Homebrew is not installed"
  fi
  for command_name in git curl; do
    if command -v "$command_name" >/dev/null 2>&1; then
      print "OK: $command_name"
    else
      print -u2 "FAIL: missing $command_name"
      failed=1
    fi
  done

  audit_mode "$HOME/.ssh" "700" || failed=1
  audit_mode "$HOME/.gnupg" "700" || failed=1
  audit_mode "$HOME/.cursor" "700" || failed=1
  audit_mode "$HOME/.kube/config" "600" || failed=1
  audit_mode "$HOME/.cursor/mcp.json" "600" || failed=1

  return "$failed"
}

if (( CHECK_ONLY )); then
  check_environment
  exit $?
fi

if [[ "$(uname -s)" != Darwin ]]; then
  print -u2 "this script requires macOS"
  exit 2
fi

if (( EUID == 0 && ! DRY_RUN )); then
  print -u2 "do not run as root; Homebrew and npm run as the normal user"
  exit 2
fi

install_homebrew() {
  command -v brew >/dev/null 2>&1 && return 0
  local installer
  installer="$(mktemp -t homebrew-install.XXXXXX)"
  trap 'rm -f "$installer"' EXIT INT TERM
  curl --proto '=https' --tlsv1.2 -fsSL \
    https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh \
    -o "$installer"
  /bin/bash "$installer"
  rm -f "$installer"
  trap - EXIT INT TERM

  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    print -u2 "Homebrew installed but brew is not on PATH"
    return 1
  fi
}

if (( DRY_RUN )) && ! command -v brew >/dev/null 2>&1; then
  print "+ install Homebrew from its official installer"
else
  install_homebrew
fi

if command -v brew >/dev/null 2>&1; then
  BREW_BIN="$(command -v brew)"
else
  BREW_BIN=brew
fi

append_line_if_missing "$HOME/.zprofile" "eval \"\$(${BREW_BIN} shellenv)\""

# CLI utilities, shells, and language runtimes
minimal_formulae=(
  # Core search, JSON/YAML, and shell navigation
  git jq yq ripgrep fd fzf bat eza zoxide direnv tree tmux
  # System monitoring, disk, and HTTP utilities
  htop btop ncdu dust curl wget openssl@3 coreutils gnu-sed
  # Linting, formatting, and language runtimes
  shellcheck shfmt python uv pipx node go
  # Git TUI, diff pager, and offline tldr pages
  lazygit git-delta tealdeer
)

# DevOps, IaC, Kubernetes, cloud, security, and network diagnostics
devops_formulae=(
  # IaC and task runners
  ansible opentofu tfenv terragrunt tflint packer go-task
  # Kubernetes and container tooling
  kubectl helm helmfile kustomize k9s kind stern krew
  podman podman-compose skopeo dive lazydocker
  # Cloud CLIs
  awscli azure-cli
  # Secrets and supply-chain security
  sops age trivy cosign syft grype
  # Network, API testing, backups, and DB client libraries
  httpie grpcurl k6 nmap mtr iperf3 socat bind tcpdump
  rclone restic smartmontools libpq
)

# DevOps GUI apps and editors
devops_casks=(
  docker podman-desktop
  visual-studio-code vscodium zed antigravity
  wireshark dbeaver-community insomnia google-cloud-sdk
)

# Desktop, browsers, security, and productivity casks
desktop_casks=(
  # Editors and containers
  visual-studio-code vscodium zed antigravity docker podman-desktop
  # Security and knowledge base
  keepassxc veracrypt obsidian
  # Browsers
  firefox google-chrome
  # Terminal, diagnostics, and API/DB tools
  iterm2 wireshark dbeaver-community insomnia
  # Window management, media, and office
  rectangle maccy flameshot vlc iina libreoffice
)

install_brew_items() {
  local kind=$1 item
  shift
  for item in "$@"; do
    if (( DRY_RUN )) && ! command -v "$BREW_BIN" >/dev/null 2>&1; then
      run "$BREW_BIN" install "--$kind" "$item"
      continue
    fi
    if "$BREW_BIN" list "--$kind" "$item" >/dev/null 2>&1; then
      print "OK: $item"
      continue
    fi
    if ! "$BREW_BIN" info "--$kind" "$item" >/dev/null 2>&1; then
      print -u2 "UNAVAILABLE: $item"
      FAILED_ITEMS+=("$kind:$item")
      continue
    fi
    if ! run "$BREW_BIN" install "--$kind" "$item"; then
      print -u2 "FAILED: $item"
      FAILED_ITEMS+=("$kind:$item")
    fi
  done
}

typeset -U selected_formulae selected_casks
selected_formulae=("${minimal_formulae[@]}")
selected_casks=()

case "$PROFILE" in
  minimal) ;;
  devops)
    selected_formulae+=("${devops_formulae[@]}")
    selected_casks+=("${devops_casks[@]}")
    ;;
  desktop)
    selected_casks+=("${desktop_casks[@]}")
    ;;
  all)
    selected_formulae+=("${devops_formulae[@]}")
    selected_casks+=("${devops_casks[@]}" "${desktop_casks[@]}")
    ;;
esac

install_brew_items formula "${selected_formulae[@]}"
if (( ${#selected_casks[@]} > 0 )); then
  install_brew_items cask "${selected_casks[@]}"
fi

configure_shell() {
  local omz="$HOME/.oh-my-zsh"
  local custom="${ZSH_CUSTOM:-$omz/custom}"
  local plugin repo destination

  if [[ ! -d "$omz/.git" ]]; then
    run git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$omz"
  elif (( ! DRY_RUN )); then
    git -C "$omz" pull --ff-only || print -u2 "WARN: could not update $omz"
  fi

  for plugin repo in \
    zsh-autosuggestions \
      https://github.com/zsh-users/zsh-autosuggestions.git \
    zsh-syntax-highlighting \
      https://github.com/zsh-users/zsh-syntax-highlighting.git \
    zsh-completions \
      https://github.com/zsh-users/zsh-completions.git; do
    destination="$custom/plugins/$plugin"
    if [[ ! -d "$destination/.git" ]]; then
      run git clone --depth 1 "$repo" "$destination"
    elif (( ! DRY_RUN )); then
      git -C "$destination" pull --ff-only \
        || print -u2 "WARN: could not update $destination"
    fi
  done

  local config_dir="$HOME/.config/sre-tools"
  run mkdir -p "$config_dir"
  run install -m 0644 "$SCRIPT_DIR/.zshrc_mac" "$config_dir/zshrc"
  append_line_if_missing \
    "$HOME/.zshrc" 'source "$HOME/.config/sre-tools/zshrc"'
}

configure_ai_clis() {
  local npm_prefix="$HOME/.local"
  local ai_packages=(
    @anthropic-ai/claude-code
    @openai/codex
    @google/gemini-cli
  )
  local pkg current_prefix=""

  run mkdir -p "$npm_prefix/bin" "$npm_prefix/lib"
  export PATH="$npm_prefix/bin:$PATH"

  if (( DRY_RUN )) && ! command -v npm >/dev/null 2>&1; then
    run npm config set prefix "$npm_prefix"
    for pkg in "${ai_packages[@]}"; do
      run npm install -g "$pkg"
    done
    return 0
  fi

  if ! command -v npm >/dev/null 2>&1; then
    print -u2 "FAILED: npm not found for user-prefix AI CLI setup"
    FAILED_ITEMS+=("npm:missing")
    return 0
  fi

  current_prefix="$(npm config get prefix 2>/dev/null || true)"
  if [[ "$current_prefix" != "$npm_prefix" ]]; then
    run npm config set prefix "$npm_prefix"
  fi

  for pkg in "${ai_packages[@]}"; do
    if ! run npm install -g "$pkg"; then
      print -u2 "FAILED: npm package $pkg"
      FAILED_ITEMS+=("npm:$pkg")
    fi
  done
}

configure_editor_extensions() {
  local vscode_extensions=(
    ms-python.python
    golang.Go
    redhat.vscode-yaml
    ms-azuretools.vscode-docker
    ms-kubernetes-tools.vscode-kubernetes-tools
    hashicorp.terraform
    davidanson.vscode-markdownlint
  )
  local editor_commands=(code codium cursor antigravity)
  local local_editor extension

  for local_editor in "${editor_commands[@]}"; do
    command -v "$local_editor" >/dev/null 2>&1 || continue
    for extension in "${vscode_extensions[@]}"; do
      run "$local_editor" --install-extension "$extension" --force || true
    done
  done
}

harden_user_configs() {
  local cursor_dir="$HOME/.cursor"
  if [[ -d "$cursor_dir" ]]; then
    run chmod 0700 "$cursor_dir"
  else
    run mkdir -p -m 0700 "$cursor_dir"
  fi
  if [[ -f "$cursor_dir/mcp.json" ]]; then
    run chmod 0600 "$cursor_dir/mcp.json"
  fi
  if [[ -f "$HOME/.kube/config" ]]; then
    run chmod 0600 "$HOME/.kube/config"
  fi
}

configure_shell
if [[ "$PROFILE" == devops || "$PROFILE" == all ]]; then
  configure_ai_clis
  configure_editor_extensions
fi
harden_user_configs

if (( ${#FAILED_ITEMS[@]} > 0 )); then
  print -u2 "Completed with unavailable/failed items: ${FAILED_ITEMS[*]}"
  exit 1
fi

print "Completed profile: $PROFILE"
