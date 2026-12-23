# Linux tools

Linux is the primary reference implementation of this repository.

| Directory | Content | Status |
| --- | --- | --- |
| [`1_shell_bash_commands/`](1_shell_bash_commands/) | Short commands for diagnostics and administration: Linux, containers/k8s, IaC/cloud, monitoring, databases, services | reference fragments, do not run the entire directory |
| [`3_scripts_bash_python/`](3_scripts_bash_python/) | Ready-to-use Bash/Python/Go utilities with `--help` and CI tests | maintained utilities + separately marked legacy examples |
| [`fedora/`](fedora/) | Rootless-first Fedora Workstation bootstrap (`tools.lock` SHA-256 CLI verification, user Flatpak `$HOME` overrides, `6_check_security.sh`) | primary, maintained |
| [`ubuntu/`](ubuntu/) | Rootless-first Ubuntu 24.04 Desktop bootstrap (`4_check_security.sh`) | 24.04 maintained, 22.04 archive |
| [`android/`](android/) | Android ADB debloat commands | reference runbook |

Canonical theory and turnkey OpenTofu lab stands (`kind`, KVM + K3s,
standalone Linux VMs, SRE incident drills) live in the companion
[knowledgebase repositories](../README.md#related-repositories).
