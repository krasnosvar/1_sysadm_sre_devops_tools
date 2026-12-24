#!/usr/bin/env bash
# Fedora workstation - reference links for tools installed by setup scripts.
# Run to print them, or read the source as a quick reference.
# Sections mirror 1_fedora-desktop-44-update.sh.

cat <<'EOF'
=======================================================================
 FEDORA WORKSTATION - DOCUMENTATION REFERENCE
=======================================================================

--- 01. BASE OS & SANDBOXES ---
  Fedora Quick Docs         https://docs.fedoraproject.org/en-US/quick-docs/
  Flatpak / Flathub         https://flathub.org
  RPM Fusion (optional)     https://rpmfusion.org/Configuration
  Podman (rootless)         https://docs.podman.io/en/latest/

--- 02. SYSTEM UTILITIES ---
  sysstat (iostat/pidstat)  https://github.com/sysstat/sysstat
  fd-find                   https://github.com/sharkdp/fd
  ripgrep                   https://github.com/BurntSushi/ripgrep
  direnv                    https://direnv.net
  fzf                       https://github.com/junegunn/fzf
  bat                       https://github.com/sharkdp/bat
  eza                       https://github.com/eza-community/eza
  zoxide                    https://github.com/ajeetdsouza/zoxide
  git-delta                 https://github.com/dandavison/delta
  tealdeer (tldr)           https://github.com/dbrgn/tealdeer
  lazygit                   https://github.com/jesseduffield/lazygit
  trash-cli                 https://github.com/andreafrancia/trash-cli
  rclone                    https://rclone.org/docs/
  restic                    https://restic.readthedocs.io
  borgbackup                https://borgbackup.readthedocs.io
  btop                      https://github.com/aristocratos/btop
  smartmontools             https://www.smartmontools.org
  lm_sensors                https://github.com/lm-sensors/lm-sensors
  intel-gpu-tools           https://drm.pages.freedesktop.org/igt-gpu-tools/
  nvtop                     https://github.com/Syllo/nvtop
  skanpage (KDE scanner)    https://apps.kde.org/skanpage/

--- 03. DESKTOP APPS (USER FLATPAK) ---
  LibreOffice               https://www.libreoffice.org/get-help/documentation/
  GIMP                      https://www.gimp.org/docs/
  Inkscape                  https://inkscape.org/learn/
  Blender                   https://docs.blender.org
  Audacity                  https://manual.audacityteam.org
  VLC                       https://wiki.videolan.org/Documentation/
  OBS Studio                https://obsproject.com/kb
  Kdenlive                  https://docs.kdenlive.org
  Krita                     https://docs.krita.org
  FreeCAD                   https://wiki.freecad.org
  OpenSCAD                  https://openscad.org/documentation.html
  KiCad                     https://docs.kicad.org
  Calibre                   https://manual.calibre-ebook.com
  mpv                       https://mpv.io/manual/
  KTorrent                  https://apps.kde.org/ktorrent/
  Obsidian                  https://help.obsidian.md
  OpenShot                  https://www.openshot.org/user-guide/
  Shotcut                   https://shotcut.org/tutorials/
  Flameshot                 https://flameshot.org/#usage
  pdftk-java                https://gitlab.com/pdftk-java/pdftk

--- 04. VIRTUALIZATION ---
  Fedora virtualization     https://docs.fedoraproject.org/en-US/quick-docs/virtualization-getting-started/
  libvirt (qemu:///session) https://libvirt.org/uri.html#qemu-uri
  virt-manager              https://virt-manager.org/

--- 05. SECURITY ---
  KeePassXC                 https://keepassxc.org/docs/

--- 06. BROWSERS (USER FLATPAK) ---
  Chromium                  https://www.chromium.org/developers/
  Google Chrome             https://support.google.com/chrome
  Brave                     https://support.brave.com
  Vivaldi                   https://help.vivaldi.com
  Floorp                    https://docs.floorp.app
  Opera                     https://help.opera.com
  Tor Browser               https://tb-manual.torproject.org

--- 07. NETWORK & VPN ---
  Wireshark                 https://www.wireshark.org/docs/
  mtr                       https://www.bitwizard.nl/mtr/
  nmap                      https://nmap.org/book/
  iperf3                    https://iperf.fr/iperf-doc.php
  tcpdump                   https://www.tcpdump.org/manpages/tcpdump.1.html
  aircrack-ng               https://www.aircrack-ng.org/documentation.html
  Remmina                   https://remmina.org/remmina-usage/
  sshuttle                  https://sshuttle.readthedocs.io
  OpenVPN                   https://openvpn.net/community-resources/
  OpenConnect               https://www.infradead.org/openconnect/
  WireGuard                 https://www.wireguard.com/quickstart/
  openfortivpn              https://github.com/adrienverge/openfortivpn
  Amnezia VPN (optional)    https://docs.amnezia.org
  v2rayN                    https://github.com/2dust/v2rayN/wiki

--- 08. DATABASE TOOLS ---
  PostgreSQL client (psql)  https://www.postgresql.org/docs/current/app-psql.html
  MariaDB client (mysql)    https://mariadb.com/kb/en/mysql-client/
  SQLite                    https://www.sqlite.org/docs.html
  pgcli                     https://www.pgcli.com
  mycli                     https://www.mycli.net
  litecli                   https://litecli.com
  usql                      https://github.com/xo/usql
  DBeaver                   https://dbeaver.io/docs/wiki/
  SQLite Browser            https://sqlitebrowser.org/help/

--- 09. DEVOPS, CONTAINERS & CLOUD ---
  Aqua (optional manager)   https://aquaproj.github.io/
  Task (go-task)            https://taskfile.dev/usage/
  OpenTofu                  https://opentofu.org/docs/
  Terragrunt                https://terragrunt.gruntwork.io/docs/
  tflint                    https://github.com/terraform-linters/tflint
  Docker CE                 https://docs.docker.com/engine/install/fedora/
  Podman (rootless)         https://docs.podman.io
  stern                     https://github.com/stern/stern
  dive                      https://github.com/wagoodman/dive
  lazydocker                https://github.com/jesseduffield/lazydocker
  kind                      https://kind.sigs.k8s.io/docs/
  trivy                     https://aquasecurity.github.io/trivy/
  kubectl                   https://kubernetes.io/docs/reference/kubectl/
  kustomize                 https://kubectl.docs.kubernetes.io/guides/
  Krew (plugin manager)     https://krew.sigs.k8s.io/docs/
  kubectl node-shell        https://github.com/kvaps/kubectl-node-shell
  k9s                       https://k9scli.io/topics/commands/
  kops                      https://kops.sigs.k8s.io/getting_started/
  Helm                      https://helm.sh/docs/
  age (encryption)          https://github.com/FiloSottile/age
  yq                        https://mikefarah.gitbook.io/yq/
  jq                        https://jqlang.github.io/jq/manual/
  AWS CLI v2                https://docs.aws.amazon.com/cli/latest/userguide/
  aws-iam-authenticator     https://docs.aws.amazon.com/eks/latest/userguide/install-aws-iam-authenticator.html
  SOPS                      https://getsops.github.io/sops/
  helm-secrets              https://github.com/jkroepke/helm-secrets
  helm-diff                 https://github.com/databus23/helm-diff
  helmfile                  https://helmfile.readthedocs.io
  istioctl                  https://istio.io/latest/docs/reference/commands/istioctl/
  jsonnet                   https://jsonnet.org/ref/language.html

--- 10. ARDUINO & ELECTRONICS ---
  Arduino IDE 2             https://docs.arduino.cc/software/ide-v2/
  minicom                   https://linux.die.net/man/1/minicom
  esptool                   https://docs.espressif.com/projects/esptool/

--- 11. PROGRAMMING LANGUAGES ---
  Node.js                   https://nodejs.org/en/docs
  Python 3                  https://docs.python.org/3/
  uv (Python pkg manager)   https://docs.astral.sh/uv/
  Ruby / Bundler            https://bundler.io/docs.html
  Go                        https://go.dev/doc/
  golangci-lint             https://golangci-lint.run/usage/install/
  protobuf / gRPC (Go)      https://grpc.io/docs/languages/go/
  Graphviz (go pprof)       https://graphviz.org/documentation/
  Neovim / LazyVim          https://neovim.io/doc/  |  https://www.lazyvim.org
  Rust / rustup / cargo     https://doc.rust-lang.org/book/  |  https://rustup.rs

--- 12. TESTING & COLLABORATION ---
  httpie                    https://httpie.io/docs/cli
  k6 (load testing)         https://grafana.com/docs/k6/latest/
  grpcurl                   https://github.com/fullstorydev/grpcurl
  Insomnia                  https://docs.insomnia.rest
  Slack                     https://slack.com/help
  Zoom                      https://support.zoom.us

--- AI TOOLS (see 5_ai_tools.sh) ---
  Claude Code               https://docs.anthropic.com/en/docs/claude-code
  Codex CLI                 https://github.com/openai/codex
  Gemini CLI                https://github.com/google-gemini/gemini-cli
  Antigravity CLI           https://antigravity.google/docs/getting-started?tab=cli
  Antigravity App & IDE     https://antigravity.google/download/?os=linux
  Aider                     https://aider.chat/docs/
  Goose                     https://block.github.io/goose/docs/
  OpenCode                  https://opencode.ai/docs
  Zed                       https://zed.dev/docs
  Cursor                    https://docs.cursor.com
  Windsurf                  https://docs.windsurf.com
  LM Studio                 https://lmstudio.ai/docs
  AnythingLLM               https://docs.anythingllm.com
  Warp terminal             https://docs.warp.dev

=======================================================================
EOF
