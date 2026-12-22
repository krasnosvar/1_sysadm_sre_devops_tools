# Windows 11 Scripts

Windows setup uses a 2-step, privilege-separated model for PowerShell
5.1+ and PowerShell 7:

1. **Step 1 - Non-Admin User Space ([`1_user_scoop.ps1`](1_user_scoop.ps1))**:
   Installs ~85% of developer, CLI, database, Kubernetes, browser, and
   editor packages into `$HOME\scoop` without Administrator rights. It
   refuses to run elevated (unless `-WhatIf` is set), installs VS Code
   extensions and npm AI CLIs (`claude-code`, `codex`, `gemini-cli`)
   as the normal user, writes `~/AGENTS.md`, and locks
   `~/.cursor/mcp.json` NTFS ACLs to the current user via `icacls`.
2. **Step 2 - Elevated System Base ([`choco.ps1`](choco.ps1))**:
   Installs only OS services, drivers, and WSL2 + Ubuntu that genuinely
   require Administrator rights (`docker-desktop`, `wireguard`,
   `openvpn`, `wireshark`, `nmap`, `sysinternals`, `veracrypt`,
   `openssh`, `powershell-core`, `microsoft-windows-terminal`).

```powershell
# Step 1a: preview user-space Scoop setup (no elevation required)
pwsh -File .\1_user_scoop.ps1 -WhatIf

# Step 1b: run user-space setup from a normal non-admin PowerShell
pwsh -File .\1_user_scoop.ps1

# Step 2a: preview elevated system/driver setup
pwsh -File .\choco.ps1 -WhatIf

# Step 2b: run from an elevated Administrator PowerShell session
pwsh -File .\choco.ps1

# Optional: include legacy Chocolatey desktop GUI packages
pwsh -File .\choco.ps1 -IncludeUserApps
```

Run Ansible and Linux-centric tools inside WSL2 Ubuntu, keeping native
`kubectl`, cloud CLIs, and container clients for Windows workflows.

Other files:

- [`powershell.sh`](powershell.sh) - command-reference fragments, not an
  executable shell script
- [`win11_lock_screen.png`](win11_lock_screen.png) - optional wallpaper
  asset

Full offline installer manifests live in
[`2_lin_win_mac_apps_bkp`](https://github.com/krasnosvar/2_lin_win_mac_apps_bkp).
Never commit credentials, SSH keys, kubeconfigs, or VPN profiles.
