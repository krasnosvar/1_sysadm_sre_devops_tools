# Fedora x86_64 Workstation Scripts (Rootless-First)

Idempotent scripts for provisioning a Fedora `x86_64` workstation after a
clean install. Run commands from this directory as a normal user (no CLI
flags needed for standard installation):

```bash
cd 1_linux/fedora
./1_fedora-desktop-44-update.sh
./2_config_zsh.sh
./3_config_nvim.sh
./4_config_vscode.sh
./5_ai_tools.sh
./6_check_security.sh
```

Open a new login shell after `2_config_zsh.sh` so `zsh`, `PATH`, and
Oh My Zsh plugins take effect.

## Rootless-First Design

Every script is safe to re-run (each step checks installed packages,
Flatpaks, and locked binary hashes before acting). Root (`sudo dnf`) is
used only where required by the OS, while user applications install into
`$HOME`:

- **Base OS & Container Runtimes (`sudo dnf`):**
  Signed Fedora packages (`opentofu`, `lazygit`, `k9s`, `trivy`,
  `go-task`, `helm`, `kustomize`, `uv`, `pipx`, `awscli2`, `gh`,
  `golang`, `rustup`), network/hardware diagnostics, and
  Docker CE (`docker-ce`, `buildx`, `compose`) alongside rootless
  `podman` (without `podman-docker`, so both runtimes coexist without
  binary or socket conflicts).
- **GUI Applications (`flatpak --user`, no root):**
  Browsers, messengers, office/media suites, database GUIs, VS Code, and
  VSCodium install per-user from Flathub. Default user overrides block
  access to `~/.ssh`, `~/.aws`, `~/.kube`, and `~/.gnupg`.
- **SHA-256 Verified CLI Binaries (`~/.local/bin`, no root):**
  Release binaries listed in [`tools.lock`](tools.lock) (`kubectl`,
  `terragrunt`, `tflint`, `stern`, `dive`, `lazydocker`, `kind`, `krew`,
  `kubectl-node_shell`, `kops`, `aws-iam-authenticator`, `sops`,
  `helmfile`, `istioctl`, `grpcurl`, `k6`) are verified with
  `sha256sum --check --strict` before extraction into `~/.local/bin`.
  For teams requiring declarative Cosign signatures, GitHub Artifact
  Attestations, SLSA provenance, and per-project version pinning,
  consider [Aqua (`aquaproj/aqua`)](https://aquaproj.github.io/).
- **User Toolchains & Portable Apps (`$HOME`, no root):**
  Python CLIs via `uv tool`, npm global prefix `~/.local`, Rust user
  toolchain via `rustup-init`, user Krew/Helm plugins, user fonts in
  `~/.local/share/fonts`, Zed in `~/.local`, and portable `v2rayN` in
  `~/Applications/v2rayN` verified against a pinned GPG fingerprint.

## Script Reference

- [`1_fedora-desktop-44-update.sh`](1_fedora-desktop-44-update.sh) -
  idempotent `x86_64` workstation setup organized into 12 application
  sections (`01` Base OS & Sandboxes, `02` System Utilities, `03`
  Desktop Apps, `04` Virtualization, `05` Security, `06` Browsers, `07`
  Network & VPN, `08` Database Tools, `09` DevOps & Cloud, `10` Arduino
  & Electronics, `11` Programming Languages, `12` Testing &
  Collaboration) mirroring [`fedora_docs.sh`](fedora_docs.sh).
- [`tools.lock`](tools.lock) - pinned upstream versions, HTTPS `x86_64`
  URLs, and 64-hex SHA-256 digests for `~/.local/bin` CLI tools.
- [`update_tools_lock.py`](update_tools_lock.py) - stdlib updater that
  checks upstream GitHub/Kubernetes releases and refreshes versions and
  SHA-256 digests in `tools.lock` (`--apply` to write updates).
- [`lib_fedora_setup.sh`](lib_fedora_setup.sh) - shared idempotent
  helpers (`dnf_install_if_missing`, `flatpak_user_install_if_missing`,
  `install_locked_tool`, `verify_tools_lock_file`, `install_v2rayn_user`,
  `install_antigravity_app_user`, `install_antigravity_ide_user`,
  `install_krew_plugins`, `install_helm_plugins`, user font and
  toolchain helpers).
- [`2_config_zsh.sh`](2_config_zsh.sh) - Zsh, Oh My Zsh,
  autosuggestions, syntax highlighting, user Powerline font in
  `~/.local/share/fonts`, OpenTofu completion, and `byobu` + `tmux` with
  an xterm-compatible Konsole keytab (`--check` diagnoses Konsole/byobu,
  `--revert` restores backup).
- [`3_config_nvim.sh`](3_config_nvim.sh) - Neovim + LazyVim setup in
  `~/.config/nvim`; preserves existing configurations.
- [`4_config_vscode.sh`](4_config_vscode.sh) - VSCodium and VS Code via
  user Flatpak, Zed and Google Antigravity IDE in user-space (`~/.local`
  and `~/Applications/antigravity-ide`), signed Cursor/Windsurf RPMs,
  shared `settings.json`, extensions, `~/AGENTS.md` (`0644`), and
  owner-only `~/.cursor/mcp.json` (`0600`).
- [`5_ai_tools.sh`](5_ai_tools.sh) - AI coding CLIs (`claude`, `codex`,
  `gemini`, `qwen`, `crush`, `agy`, `aider`, `opencode`, `goose`,
  `lms`), user agent plugins, Warp, Google Antigravity AppImage & IDE,
  LM Studio launcher, and AnythingLLM AppImage.
- [`6_check_security.sh`](6_check_security.sh) - read-only workstation
  security audit (no `sudo`, no writes): checks `tools.lock` digests,
  stale `/usr/local/bin` root binaries, `0700`/`0600` secret
  permissions, user Flatpak `$HOME` overrides, and unsigned
  `gpgcheck=0` root repositories.
- [`check_ai_tools.py`](check_ai_tools.py) - offline unit test suite for
  `5_ai_tools.sh` modes using stub CLIs without network or host edits.
- [`fedora_docs.sh`](fedora_docs.sh) - printable reference links
  mirroring sections `01`..`12` of `1_fedora-desktop-44-update.sh`.
- [`fedora-coreos/`](fedora-coreos/) - separate workflow for Fedora
  CoreOS VMs on libvirt/KVM (`pure_install_on_libvirt.sh`, Ignition
  samples, and historical reference configs).

> [!WARNING]
> Host-installed IDE extensions, npm/Python CLI agents, and AppImages
> run as your normal user and therefore have read access to `$HOME`.
> Keep `~/.ssh` (`0700`), `~/.kube/config` (`0600`), and
> `~/.cursor/mcp.json` (`0600`) owner-only.

## AI Tools: After Installation

Run the installer as your normal user and select one mode:

```bash
./5_ai_tools.sh --status        # Versions and plugin lists; no writes
./5_ai_tools.sh --plugins-only  # Missing plugins for existing CLIs
./5_ai_tools.sh                 # Full workstation installation/update
./5_ai_tools.sh --help
```

`--status` reports missing tools and continues. It exits nonzero when an
installed CLI fails to report its version or plugins. Plugin discovery
may contact remote catalogs; it is not an offline or auth test.

`--plugins-only` requires `codex`, `claude`, `agy`, `git`, `jq`, and
`node` on `PATH`. It checks all prerequisites before modifying plugin
installations and does not install CLIs, IDEs, or RPM packages. Existing
plugin versions and disabled states are preserved across modes.

Installed user-scoped plugins:

- **Ponytail** and **Superpowers** - Codex, Claude Code, Antigravity CLI
- **Context7** - library documentation lookup for Claude Code
- **Playwright** - test browser automation for Claude Code

Account sign-in, Slack/Atlassian/GitLab integrations, and browser
extensions are configured interactively in each client. Playwright runs
an isolated test browser and does not attach to existing browser
sessions. Do not send secrets in Context7 documentation queries.

Sources:

- https://github.com/DietrichGebert/ponytail/blob/main/INSTALL.md
- https://antigravity.google/docs/getting-started?tab=cli
- https://github.com/anthropics/claude-plugins-official
- https://github.com/obra/superpowers

### Optional Codex MCP Integrations

Context7 and Playwright can also be registered directly in Codex when
absent:

```bash
codex mcp list
codex mcp add context7 --url https://mcp.context7.com/mcp
codex mcp add playwright -- npx -y @playwright/mcp@latest
```

If Codex opens an OAuth flow for Context7, complete it in the browser or
retry with `codex mcp login context7`, then restart Codex.

### Invoking Ponytail & Superpowers

Open a new agent session after installation. Send these commands inside
the agent chat (not in Bash):

```text
Codex:
$ponytail:ponytail full
$ponytail:ponytail-review Check current diff, do not modify files.

Claude Code:
/ponytail:ponytail full
/ponytail:ponytail-review

Antigravity CLI:
/ponytail
```

`full` chooses the smallest complete solution with required validation;
`lite` is lighter; `ultra` challenges optional scope. Type
`stop ponytail` to end the mode in the current session without removing
the plugin.

Use Ponytail `full` by default. For hard bugs, combine Superpowers
`systematic-debugging` to confirm root cause before making a minimal
fix. Repository rules and explicit user instructions always take
precedence over plugin defaults.

### Hooks & Trust

Hooks are local commands triggered by agent events (such as
`SessionStart`, `SubagentStart`, and `UserPromptSubmit`, which invoke
Node.js scripts in Ponytail). In Codex, open `/hooks`, inspect the
script paths and events, and grant trust explicitly. Review hook script
diffs before trusting plugin updates.

### Disabling or Removing Plugins

```bash
claude plugin disable ponytail@ponytail --scope user
agy plugin disable ponytail
codex plugin remove ponytail@ponytail
```

Disabled plugins remain disabled on subsequent `5_ai_tools.sh` runs;
removed plugins are reinstalled on the next plugin pass.

## Private Data

Never commit secrets to git. Store credentials outside the repository,
for example in an encrypted backup or an owner-only local folder:

```bash
mkdir -p "$HOME/.config/workstation-restore"
chmod 0700 "$HOME/.config/workstation-restore"
```

Keep outside git:

- `private.env` (public template:
  [`private/private.env.sample`](private/private.env.sample))
- `~/.ssh/`, `~/.gnupg/`, `~/.aws/`
- kubeconfigs (`0600`) and cloud CLI profiles
- VPN configs and WireGuard/OpenVPN keys
- SOPS `age` keys and password databases
- `~/.cursor/mcp.json` (`0600`) when populated with real API tokens

## Quick Verification

```bash
(for script in ./*.sh; do bash -n "$script" || exit 1; done)
bash -c 'set -euo pipefail
  . ./lib_fedora_setup.sh
  verify_tools_lock_file ./tools.lock'
python3 check_ai_tools.py
./6_check_security.sh
npm config get prefix   # expected: $HOME/.local
```
