#!/usr/bin/env bash
set -euo pipefail

# Read-only security & rootless hygiene check for a Fedora workstation.
# Requires no sudo password, modifies nothing, and exits nonzero when
# weak permissions, unsigned root repositories, or binary shadowing are found.

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
LOCKFILE="$SCRIPT_DIR/tools.lock"
# shellcheck source=lib_fedora_setup.sh
. "$SCRIPT_DIR/lib_fedora_setup.sh"

usage() {
  cat <<'EOF'
Usage: 6_check_security.sh [--help]

Read-only workstation security audit (no sudo, no writes):
  1. Validates tools.lock HTTPS URLs and 64-hex SHA-256 digests
  2. Checks ~/.local/bin PATH precedence and stale /usr/local/bin binaries
  3. Checks 0700/0600 permissions on SSH, GPG, kubeconfig, and MCP secrets
  4. Checks user Flatpak overrides protecting ~/.ssh, ~/.aws, ~/.kube, ~/.gnupg
  5. Checks subuid/subgid mapping and /etc/yum.repos.d for gpgcheck=0 repos

Exit codes:
  0  All security checks passed
  1  One or more security warnings found
  2  Invalid CLI option
EOF
}

if [ "$#" -gt 0 ]; then
  case "$1" in
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
fi

issues=0

log "1. Validating tools.lock integrity"
verify_tools_lock_file "$LOCKFILE"

log "2. Checking ~/.local/bin PATH precedence & legacy /usr/local/bin binaries"
case ":$PATH:" in
  *":$HOME/.local/bin:"*)
    log "OK: $HOME/.local/bin is in PATH"
    ;;
  *)
    warn "MISSING: $HOME/.local/bin is not in current PATH"
    issues=$((issues + 1))
    ;;
esac

stale_bins=()
while IFS='|' read -r bin_name _; do
  case "$bin_name" in ""|\#*) continue ;; esac
  if [ -x "/usr/local/bin/$bin_name" ]; then
    stale_bins+=("/usr/local/bin/$bin_name")
  fi
done < "$LOCKFILE"
if [ "${#stale_bins[@]}" -gt 0 ]; then
  warn "Legacy root binaries in /usr/local/bin: ${stale_bins[*]}"
  issues=$((issues + 1))
else
  log "OK: no legacy root binaries shadowing tools.lock in /usr/local/bin"
fi

log "3. Auditing permissions on credential directories & secret files"
for dir_path in \
  "$HOME/.ssh" \
  "$HOME/.gnupg" \
  "$HOME/.config/workstation-restore"; do
  [ -d "$dir_path" ] || continue
  mode="$(stat -c '%a' "$dir_path" 2>/dev/null || true)"
  if [ "$mode" = "700" ]; then
    log "OK: $dir_path (mode 700)"
  else
    warn "WEAK PERMISSIONS: $dir_path is mode ${mode:-unknown} (expected 700)"
    issues=$((issues + 1))
  fi
done

for file_path in \
  "$HOME/.kube/config" \
  "$HOME/.cursor/mcp.json" \
  "$HOME/.config/workstation-restore/private.env"; do
  [ -f "$file_path" ] || continue
  mode="$(stat -c '%a' "$file_path" 2>/dev/null || true)"
  if [ "$mode" = "600" ]; then
    log "OK: $file_path (mode 600)"
  else
    warn "WEAK PERMISSIONS: $file_path is mode ${mode:-unknown} (expected 600)"
    issues=$((issues + 1))
  fi
done

log "4. Checking user Flatpak credential directory overrides"
if command -v flatpak >/dev/null 2>&1; then
  fp_overrides="$(flatpak override --user --show 2>/dev/null || true)"
  missing_fp=()
  for protected in '~/.ssh' '~/.aws' '~/.kube' '~/.gnupg'; do
    if ! grep -Fq "!$protected" <<< "$fp_overrides"; then
      missing_fp+=("$protected")
    fi
  done
  if [ "${#missing_fp[@]}" -eq 0 ]; then
    log "OK: user Flatpaks are blocked from reading SSH/AWS/Kube/GPG dirs"
  else
    warn "User Flatpak overrides missing for: ${missing_fp[*]}"
    issues=$((issues + 1))
  fi
else
  log "SKIP: flatpak not installed"
fi

log "5. Checking container subuid/subgid & unsigned root RPM repositories"
if grep -q "^${USER}:" /etc/subuid 2>/dev/null \
  && grep -q "^${USER}:" /etc/subgid 2>/dev/null; then
  log "OK: rootless subuid/subgid mapping configured for $USER"
else
  warn "MISSING: subuid/subgid mapping for $USER (needed for rootless podman)"
  issues=$((issues + 1))
fi

if id -nG "$USER" 2>/dev/null | tr ' ' '\n' | grep -qx 'docker'; then
  log "NOTE: user '$USER' is in 'docker' group (expected for Docker CE)"
fi

if [ -d /etc/yum.repos.d ]; then
  for repo_file in /etc/yum.repos.d/*.repo; do
    [ -f "$repo_file" ] || continue
    if grep -Eq '^[[:space:]]*gpgcheck[[:space:]]*=[[:space:]]*0' \
      "$repo_file" 2>/dev/null; then
      warn "UNSIGNED ROOT REPO (gpgcheck=0): $repo_file"
      issues=$((issues + 1))
    fi
  done
fi

if [ "$issues" -eq 0 ]; then
  log "Security audit passed with zero warnings."
  exit 0
fi

warn "Security audit finished with $issues warning(s)."
exit 1
