# Linux Built-In Commands & Operational Reference

Copy-paste operational command fragments grouped by subsystem. These
`.sh` files are readable reference runbooks rather than standalone
scripts meant to be executed blindly from top to bottom.

0. [`0_oneliners.sh`](0_oneliners.sh) - common one-liners (package
   updates, deleted-open file cleanup, password generation)
1. [`1_kernel_hard_system_ps/`](1_kernel_hard_system_ps/) - kernel and
   hardware diagnostics (`sysctl`, `procfs`, `udev`, `systemd`,
   `chrony`, `lsof`, Wi-Fi, GRUB2, SELinux, OOM killer & PSI, `vmstat`,
   `iostat`, `pidstat`, `strace`, `perf`, `bpftrace`)
2. [`2_disks_mount_lvm_nfs/`](2_disks_mount_lvm_nfs/) - storage and
   filesystems (`dd`, `parted`, LVM, `mount`, NFS, multipath,
   `smartctl`, NVMe/SSD wear, inodes, swap)
3. [`3_users_and_groups/`](3_users_and_groups/) - identity, permissions,
   and isolation (`useradd`, `chmod`, ACLs, `sudo`, `ldapsearch`,
   `vipw`, `sssd`, and
   [`rootless_sandboxing.sh`](3_users_and_groups/rootless_sandboxing.sh)
   with Flatpak/`bwrap`/`systemd --user` confinement)
4. [`4_network_utils_commands/`](4_network_utils_commands/) - networking
   (`ip`, `ss`, `dig`, `ethtool`, `ssh`, `curl`/`httpie`, `nmap`,
   `tcpdump`, `iptables`/`firewalld`/`ufw`, `nftables`, `mtr`,
   WireGuard, `certbot`, Samba, Wi-Fi)
5. [`5_packages_apt_yum_pip/`](5_packages_apt_yum_pip/) - package
   managers (`apt`/`dpkg`, `dnf`/`rpm`/`flatpak`, `pip`, `uv`/`pipx`,
   `snap`)
6. [`6_text_manipulation_utils/`](6_text_manipulation_utils/) - text and
   structured data (`awk`, `sed`, `grep`/`rg`, `jq`/`yq`, `cut`, `sort`,
   `xargs`, `diff`)
7. [`7_files_folders_manipulation_utils/`](7_files_folders_manipulation_utils/)
   - file operations (`find`, `cp`, `rm`, `rename`, archives,
   `trash-cli`)
8. [`8_sh_bash_zsh_scripting/`](8_sh_bash_zsh_scripting/) - shell
   scripting (`bash`, `zsh`, `crontab`, history, completion,
   `byobu`/`tmux`, `vim`)
9. [`9_modern_cli_alternatives.sh`](9_modern_cli_alternatives.sh) -
   modern CLI replacements (`bat`, `eza`, `fd`, `ripgrep`, `fzf`,
   `zoxide`, `atuin`, `btop`, `duf`, `dust`, `glow`, `delta`, `starship`)
10. [`10_containers_k8s/`](10_containers_k8s/) - Docker, rootless
    Podman, `crictl`, `kubectl` (+ plugins), `kustomize`, `helm` (+
    `helm-secrets`),
    [`kind_stern_trivy_dive.sh`](10_containers_k8s/kind_stern_trivy_dive.sh),
    ArgoCD, `etcdctl`, `k9s`, kubeconfig/RBAC
11. [`11_virt_iac_cloud/`](11_virt_iac_cloud/) - KVM/`virsh`,
    OpenTofu/Terraform/Terragrunt, `cloud-init`, Ansible (+ Vault,
    Galaxy, venv), GitLab, DigitalOcean, Yandex Cloud, SOPS/`age`/GPG,
    VMware vSphere/vRA
12. [`12_monitoring_logs/`](12_monitoring_logs/) - Prometheus, Loki,
    VictoriaMetrics, distributed tracing, Elasticsearch, `rsyslog`,
    `logrotate`
13. [`13_db_storage/`](13_db_storage/) - PostgreSQL, MySQL, MongoDB, SQL
    syntax, MinIO `mc`
14. [`14_services/`](14_services/) - Nginx, `keepalived`, `apcupsd`
15. [`direnv.sh`](direnv.sh) - `direnv` per-directory environment setup
