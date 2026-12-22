# macOS Scripts

[`update-mac.zsh`](update-mac.zsh) - standalone, idempotent macOS bootstrap
using Homebrew. Running it with no arguments applies the full `--all`
profile. It supports Apple Silicon and Intel prefixes, installs user
AI CLIs via `npm` into `~/.local` without `sudo`, and avoids storing
personal Git identity or secrets.

```bash
# Run full workstation setup (default: --all)
./update-mac.zsh

# Read-only check of prerequisites and sensitive file permissions
./update-mac.zsh --check

# Preview a specific profile without modifying the system
./update-mac.zsh --devops --dry-run
```

Profiles: `--minimal`, `--devops`, `--desktop`, `--all` (default).
`devops` and `all` include `zed`, Google Antigravity, editor extensions,
and user-prefix npm AI CLIs (`claude-code`, `codex`, `gemini-cli`). The
script also enforces `0700` on `~/.cursor` and `0600` on
`~/.cursor/mcp.json` and `~/.kube/config` when present; `--check` audits
those paths plus `~/.ssh` and `~/.gnupg`. Unavailable items are collected
and reported at the end with exit code 1.

Other files:

- [`.zshrc_mac`](.zshrc_mac) - portable Zsh fragment installed into
  `~/.config/sre-tools/zshrc` with `tofu` bashcompinit completion,
  `~/.local/bin`, and krew `PATH` setup
- [`commands.zsh`](commands.zsh) - macOS command-reference fragments
- [`fedora-asahi-update.sh`](fedora-asahi-update.sh) - separate legacy
  Fedora Asahi setup notes, not part of the macOS Homebrew bootstrap
- [`remap-keyboard.sh`](remap-keyboard.sh) - keyboard remapping notes

Offline installer archives and package manifests live in
[`2_lin_win_mac_apps_bkp`](https://github.com/krasnosvar/2_lin_win_mac_apps_bkp).
Store SSH/GPG keys, VPN profiles, cloud credentials, and MCP tokens
outside git.
