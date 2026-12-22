# Historical Terraform Example

This directory is preserved as an archival reference and is not part of
the maintained Fedora bootstrap. It uses legacy `dmacvicar/libvirt` and
`ignition` provider schemas; do not apply it without migrating provider
versions, variables, and state management.

For quick local Fedora CoreOS VM provisioning on libvirt, use
[`../pure_install_on_libvirt.sh`](../pure_install_on_libvirt.sh), which
accepts the qcow2 image and Ignition file as explicit CLI arguments.
Maintained infrastructure labs live in
[`5_devops_sre_knowledgebase`](https://github.com/krasnosvar/5_devops_sre_knowledgebase).
