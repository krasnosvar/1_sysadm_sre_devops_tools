# SysAdmin / SRE / DevOps Guide

Diagnostic commands, working configurations, automation utilities, and
workstation recovery scripts. This repository answers "how to perform an
operational task" and does not duplicate the educational knowledge bases
of the series.

## Quick Navigation

- [`1_linux/`](1_linux/) - Linux command reference, bootstrap scripts,
  and main automation toolkit
- [`1_linux/1_shell_bash_commands/`](1_linux/1_shell_bash_commands/) -
  command reference by topic: system, disks, network, containers/k8s,
  IaC/cloud, monitoring, databases, services
- [`1_linux/fedora/`](1_linux/fedora/) - primary rootless-first
  bootstrap for Fedora Workstation
- [`1_linux/ubuntu/`](1_linux/ubuntu/) - Ubuntu 24.04 bootstrap and
  explicitly marked archive of older versions
- [`1_linux/3_scripts_bash_python/`](1_linux/3_scripts_bash_python/) -
  ready-to-use Bash, Python, and Go utilities for operational tasks
- [`1_linux/android/`](1_linux/android/) - rootless Android ADB
  diagnostics and bloatware cleanup runbooks
- [`2_win/`](2_win/) - Windows / PowerShell bootstrap and commands
- [`3_macos/`](3_macos/) - macOS and Fedora Asahi bootstrap
- [`4_ai_tools/`](4_ai_tools/) - curated map of AI tools: coding agents,
  local LLMs, assistants, and creative tools

The `.sh` files in command-reference directories are readable command
fragments with shell highlighting rather than standalone programs. Files
explicitly documented as utilities or bootstrap scripts are executable.

## How to Choose an Automation Language

- **Bash** - glue local Unix CLI tools sequentially or document a short
  runbook with minimal dependencies.
- **Python** - parse or transform JSON/YAML/CSV reliably, call cloud
  APIs, and process structured data streams.
- **Go** - probe network targets concurrently, write long-lived agents
  or exporters, and ship a single static binary.
- **YAML / HCL / Ansible** - describe desired infrastructure or service
  state declaratively rather than hiding it in procedural scripts.

If a task is solved by a short `jq`, `yq`, or `kubectl` invocation, a
new script is unnecessary. Choose Python or Go when they materially
improve reliability, testability, or concurrency.

## Related Repositories

- [`2_lin_win_mac_apps_bkp`](https://github.com/krasnosvar/2_lin_win_mac_apps_bkp)
  - offline copies of installers, ISOs, and package manifests
- [`3_go_my_knowledgebase`](https://github.com/krasnosvar/3_go_my_knowledgebase)
  - Go language, concurrency, backend, and system design
- [`4_python_my_knowledgebase`](https://github.com/krasnosvar/4_python_my_knowledgebase)
  - Python language, libraries, backend, and system design
- [`5_devops_sre_knowledgebase`](https://github.com/krasnosvar/5_devops_sre_knowledgebase)
  - DevOps/SRE/MLOps theory, labs, and roadmap
- [`6_ai_engineering_knowledgebase`](https://github.com/krasnosvar/6_ai_engineering_knowledgebase)
  - AI/ML/LLM engineering: from ML fundamentals to RAG, agents, serving

Theory, exercises, learning links, and mini-projects belong in the
corresponding knowledgebase repository, not here.

## Security

- Never commit secrets, kubeconfigs, SSH/VPN keys, personal usernames,
  or production inventories.
- Review placeholders, target environments, and destructive flags before
  executing any command.
- Run workstation bootstraps with `--check` and `--dry-run` first.
- Prefer user-space installations (`~/.local/bin` with SHA-256 lockfile,
  `flatpak --user` with `$HOME` credential overrides, `uv tool`, and
  rootless `podman`) over third-party root repositories.

## Checks

GitHub Actions validates maintained Bash/Zsh/PowerShell scripts, checks
`tools.lock` digests and relative Markdown links, compiles Go utilities
(`gofmt`, `go vet`, `go test`), and runs Ruff + unit tests for Python.
Command-reference `.sh` fragments are intentionally excluded from
`bash -n`.
