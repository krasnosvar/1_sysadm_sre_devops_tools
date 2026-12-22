#!/usr/bin/env bash
set -euo pipefail

# Read-only security & rootless hygiene check for an Ubuntu workstation.
# Requires no sudo password, modifies nothing, and exits nonzero when
# weak permissions, classic snaps, or binary shadowing are found.

SCRIPT_DIR="$(dirname "$(realpath "$0")")"
LOCKFILE="$SCRIPT_DIR/../../fedora/tools.lock"

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage: 4_check_security.sh [--help]

Read-only Ubuntu workstation security audit (no sudo, no writes):
  1. Validates shared tools.lock HTTPS URLs and 64-hex SHA-256 digests
  2. Checks ~/.local/bin PATH precedence and stale /usr/local/bin binaries
  3. Checks 0700/0600 permissions on SSH, GPG, kubeconfig, and MCP secrets
  4. Checks user Flatpak overrides protecting ~/.ssh, ~/.aws, ~/.kube, ~/.gnupg
  5. Warns on unconfined `classic` Snap packages

Exit codes:
  0  All security checks passed
  1  One or more security warnings found
  2  Invalid CLI option
EOF
}

if [ "$#" -gt 0 ]; then
  case "$1" in
    -h|--help) usage; exit 0 ;;
    *) printf 'Unknown option: %s (see --help)\n' "$1" >&2; exit 2 ;;
  esac
fi

[ -f "$LOCKFILE" ] || die "Lockfile not found: $LOCKFILE"

issues=0
count=0
lineno=0

log "1. Validating shared tools.lock integrity"
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  case "$line" in ""|\#*) continue ;; esac
  IFS='|' read -r name version fmt member url sha extra <<< "$line"
  [ -z "${extra:-}" ] || die "$LOCKFILE:$lineno: unexpected extra fields"
  [ -n "$name" ] && [ -n "$version" ] && [ -n "$member" ] \
    || die "$LOCKFILE:$lineno: empty required field"
  case "$fmt" in raw|targz|zip) ;; *) die "$LOCKFILE:$lineno: bad format" ;; esac
  case "$url" in https://*) ;; *) die "$LOCKFILE:$lineno: non-HTTPS URL" ;; esac
  [[ "$sha" =~ ^[0-9a-f]{64}$ ]] || die "$LOCKFILE:$lineno: invalid SHA-256"
  count=$((count + 1))
done < "$LOCKFILE"
log "OK: verified $count locked CLI definitions"

log "2. Checking ~/.local/bin PATH precedence & legacy /usr/local/bin binaries"
case ":$PATH:" in
  *":$HOME/.local/bin:"*) log "OK: $HOME/.local/bin is in PATH" ;;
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
for dir_path in "$HOME/.ssh" "$HOME/.gnupg"; do
  [ -d "$dir_path" ] || continue
  mode="$(stat -c '%a' "$dir_path" 2>/dev/null || true)"
  if [ "$mode" = "700" ]; then
    log "OK: $dir_path (mode 700)"
  else
    warn "WEAK PERMISSIONS: $dir_path is mode ${mode:-unknown} (expected 700)"
    issues=$((issues + 1))
  fi
done

for file_path in "$HOME/.kube/config" "$HOME/.cursor/mcp.json"; do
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

log "5. Checking for unconfined classic Snap packages"
if command -v snap >/dev/null 2>&1; then
  classic_snaps="$(
    snap list 2>/dev/null | awk 'NR > 1 && $NF ~ /classic/ {print $1}' || true
  )"
  if [ -n "$classic_snaps" ]; then
    warn "Unconfined classic snaps installed (prefer tools.lock or Flatpak):"
    warn "  $(tr '\n' ' ' <<< "$classic_snaps")"
    issues=$((issues + 1))
  else
    log "OK: zero classic snaps installed"
  fi
else
  log "SKIP: snap not installed"
fi

if [ "$issues" -eq 0 ]; then
  log "Ubuntu security audit passed with zero warnings."
  exit 0
fi

warn "Ubuntu security audit finished with $issues warning(s)."
exit 1
