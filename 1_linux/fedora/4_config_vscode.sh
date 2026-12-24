#!/usr/bin/env bash
# VS Code, VSCodium, Zed & AI IDE forks idempotent setup script.
#
# Rootless-first where available:
#   - VSCodium and VS Code install via user Flatpak (no root/sudo)
#   - Zed and Google Antigravity IDE install in user-space (~/.local,
#     ~/Applications/antigravity-ide) without root
#   - Cursor and Windsurf install via signed RPM packages (gpgcheck=1)
#   - Distributes settings.json, extensions, ~/AGENTS.md (0644), and owner-only
#     ~/.cursor/mcp.json (0600)

set -euo pipefail

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
# shellcheck source=lib_fedora_setup.sh
. "$SCRIPT_DIR/lib_fedora_setup.sh"

[ "$#" -eq 0 ] \
  || die "No flags required; run ./4_config_vscode.sh (idempotent)."

require_not_root
require_fedora_x86_64

log "======================================================================"
log "1. Installing Editors & IDEs"
log "======================================================================"

# Rootless user Flatpaks for VS Code & VSCodium
dnf_install_if_missing flatpak curl jq tar
flatpak_harden_user_overrides
flatpak_user_install_if_missing flathub \
  com.vscodium.codium \
  com.visualstudio.code

# AI IDE forks (signed Cursor & Windsurf RPMs + user-space Antigravity IDE)
configure_ai_ide_rpm_repos
dnf_status=0
sudo dnf check-update || dnf_status=$?
case "$dnf_status" in
  0|100) ;;
  *) die "dnf check-update failed (exit $dnf_status)" ;;
esac
dnf_install_if_missing cursor windsurf
install_antigravity_ide_user

# Zed - installs into ~/.local without root
if command -v zed >/dev/null 2>&1; then
  log "Zed already installed: $(command -v zed)"
else
  log "Installing Zed into ~/.local..."
  run_https_bash_installer https://zed.dev/install.sh
fi
ensure_local_bin_path "$HOME/.local/bin"

log "======================================================================"
log "2. Distributing settings.json"
log "======================================================================"

SETTINGS_FILE="${SCRIPT_DIR}/files/vscode/settings.json"
if [ -f "$SETTINGS_FILE" ]; then
  for user_dir in \
    "$HOME/.config/Code/User" \
    "$HOME/.config/VSCodium/User" \
    "$HOME/.config/Cursor/User" \
    "$HOME/.config/Antigravity IDE/User" \
    "$HOME/.config/Windsurf/User" \
    "$HOME/.codeium/windsurf/User" \
    "$HOME/.var/app/com.visualstudio.code/config/Code/User" \
    "$HOME/.var/app/com.vscodium.codium/config/VSCodium/User"; do
    mkdir -p "$user_dir"
    install -m 0644 "$SETTINGS_FILE" "$user_dir/settings.json"
  done
  log "settings.json distributed to all IDE user config directories."
else
  warn "$SETTINGS_FILE not found, skipping settings distribution."
fi

log "======================================================================"
log "3. Installing Extensions"
log "======================================================================"

extensions=(
  ms-python.python
  golang.Go
  mathiasfrohlich.kotlin
  redhat.vscode-yaml
  ms-azuretools.vscode-docker
  ms-kubernetes-tools.vscode-kubernetes-tools
  hashicorp.terraform
  ms-vscode-remote.remote-containers
  eamodio.gitlens
  gitlab.gitlab-workflow
  mtxr.sqltools
  davidanson.vscode-markdownlint
  domdomegg.markdown-inline-preview-vscode
  tomoki1207.pdf
  Codeium.codeium
  github.copilot-chat
  usernamehw.errorlens
  t-p-f.go-group-imports
  Gruntfuggly.todo-tree
  alefragnani.Bookmarks
  humao.rest-client
  esbenp.prettier-vscode
)

for ideEditor in code codium cursor windsurf antigravity-ide; do
  if command -v "$ideEditor" >/dev/null 2>&1; then
    log "Installing extensions via $ideEditor..."
    for ext in "${extensions[@]}"; do
      "$ideEditor" --install-extension "$ext" --force || true
    done
  fi
done

for fp_app in com.vscodium.codium com.visualstudio.code; do
  if flatpak info --user "$fp_app" >/dev/null 2>&1; then
    log "Installing extensions into user Flatpak $fp_app..."
    for ext in "${extensions[@]}"; do
      flatpak run --user "$fp_app" --install-extension "$ext" --force || true
    done
  fi
done

log "======================================================================"
log "4. Agent Rules & Owner-Only MCP Configuration"
log "======================================================================"

CURSOR_CONFIG_DIR="${HOME}/.cursor"
AGENTS_FILE="${HOME}/AGENTS.md"
MCP_FILE="${CURSOR_CONFIG_DIR}/mcp.json"

mkdir -p -m 0700 "${CURSOR_CONFIG_DIR}"
chmod 0700 "${CURSOR_CONFIG_DIR}"

write_file_if_changed "${AGENTS_FILE}" 0644 <<'EOF'
# AI Agent General Rules
# Strict minimal-edit discipline & professional coding standards

## 1. Core Principles
- Use asserted inputs exactly as provided; never normalize, auto-correct,
  or invent defaults.
- Reject missing prerequisites immediately with explicit errors.
- Limit edits to in-scope targets; preserve existing style, design, and
  behavior elsewhere.
- Address only the requested scenario; skip speculative implementations or
  "just in case" branches.
- Fail fast in both logic and process - propagate clear, actionable errors
  at the first sign of invalid state.

## 2. Golang Development Standards
- **Error Handling:** Never swallow errors. Always check `if err != nil`
  and return explicitly. Use `fmt.Errorf("...: %w", err)` to wrap errors.
- **Panics:** Avoid `panic()` in production code. Return errors instead.
- **Concurrency:** Avoid goroutine leaks. Pass `context.Context` as the
  first argument in async/blocking functions and coordinate with `errgroup`
  or `sync.WaitGroup`.
- **Testing:** Write table-driven tests (`[]struct{ name string ... }`)
  for new logic.
- **Formatting:** Format with `gofumpt` and pass `golangci-lint`.
- **Pointers:** Be explicit with pointer vs value semantics.

## 3. Kubernetes & DevOps
- **Immutability:** Treat infrastructure as immutable; use IaC
  (Terraform/OpenTofu/Ansible) rather than ad-hoc host edits.
- **Terraform/Terragrunt:** Format with `tofu fmt` / `terraform fmt` and
  `terragrunt hclfmt`. Never hardcode secrets; use SOPS or Vault.
- **Kubernetes Resources:** Always define CPU/Memory `requests` and
  `limits`, explicit `readinessProbe` and `livenessProbe`, and pinned image
  tags instead of `latest`.
- **Helm:** Quote string template expansions `{{ .Values.val | quote }}`
  to prevent YAML injection.

## 4. Troubleshooting
- Revert experimental changes once diagnosis is complete.
- Apply a single clean fix after establishing the root cause and document
  why in commit messages.
- Rely on logs, metrics, and `strace` rather than guessing.
EOF

# Enforce mode 0600 because users place personal API tokens in mcp.json.
if [ -f "${MCP_FILE}" ]; then
  chmod 0600 "${MCP_FILE}"
  log "Preserving existing MCP config (enforced mode 0600): ${MCP_FILE}"
else
  write_file_if_changed "${MCP_FILE}" 0600 <<'EOF'
{
  "mcpServers": {
    "context7": {
      "url": "https://mcp.context7.com/mcp",
      "headers": {
        "CONTEXT7_API_KEY": "YOUR_API_KEY"
      }
    },
    "fetch": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-fetch"]
    },
    "memory": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-memory"]
    },
    "github": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-github"],
      "env": {
        "GITHUB_PERSONAL_ACCESS_TOKEN": "<YOUR_GITHUB_TOKEN>"
      }
    },
    "kubernetes": {
      "command": "npx",
      "args": ["-y", "@modelcontextprotocol/server-kubernetes"]
    }
  }
}
EOF
fi

log "Configuration complete!"
log "  1. ${AGENTS_FILE} (mode 0644)"
log "  2. ${MCP_FILE} (mode 0600 - store tokens locally, never in git)"
