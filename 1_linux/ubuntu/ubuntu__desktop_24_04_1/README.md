# Ubuntu Desktop 24.04+ Rootless-First Bootstrap

Idempotent workstation setup for Ubuntu 24.04 and newer (`x86_64`)
without third-party PPAs, hardcoded user paths, or unconfined
`snap --classic` packages.

```bash
cd 1_linux/ubuntu/ubuntu__desktop_24_04_1
./1_update-desktop-u24_04_1desk.sh --dry-run
./1_update-desktop-u24_04_1desk.sh
./2_config_zsh.sh
./3_config_nvim.sh
./4_check_security.sh
```

## Rootless-First Architecture

- **OS Base (`sudo apt-get`):** official Ubuntu packages only (core CLI,
  `trash-cli`, `flatpak`, network/VPN tools, `docker.io` alongside
  rootless `podman`, `libvirt`, Python/Go/Node).
- **GUI Applications (`flatpak --user`, no root):** Obsidian, VS Code,
  VSCodium, DBeaver, Insomnia, KeePassXC, Brave, Zoom, Slack, Telegram,
  and desktop suites install per-user from Flathub with `--nofilesystem`
  overrides protecting `~/.ssh`, `~/.aws`, `~/.kube`, and `~/.gnupg`.
- **SHA-256 Verified CLI Binaries (`~/.local/bin`, no root):** shares
  [`../../fedora/tools.lock`](../../fedora/tools.lock) (`kubectl`,
  `terragrunt`, `tflint`, `stern`, `dive`, `lazydocker`, `kind`, `krew`,
  `kubectl-node_shell`, `kops`, `sops`, `helmfile`, `istioctl`,
  `grpcurl`, `k6`), verifying every SHA-256 digest before extraction.

## Scripts

- [`1_update-desktop-u24_04_1desk.sh`](1_update-desktop-u24_04_1desk.sh)
  - categorized (`01`..`10`) idempotent installer (`--dry-run`,
  `--help`); runs all sections when invoked with no flags
- [`2_config_zsh.sh`](2_config_zsh.sh) - Zsh, Powerline fonts,
  `trash-cli`, Oh My Zsh, autosuggestions, syntax highlighting, and
  `~/.config/sre-tools/zshrc`
- [`3_config_nvim.sh`](3_config_nvim.sh) - Neovim, `vi`/`vim`
  alternatives, and idempotent LazyVim configuration in `~/.config/nvim`
- [`4_check_security.sh`](4_check_security.sh) - read-only security
  audit (no `sudo`, no writes): checks `tools.lock` digests, `0700`/`0600`
  credential permissions, Flatpak `$HOME` overrides, and classic snaps

Large offline installer manifests belong in
[`2_lin_win_mac_apps_bkp`](https://github.com/krasnosvar/2_lin_win_mac_apps_bkp).
Configure Git identity and credentials outside git.
