# cloud-init - VM first-boot provisioning, validation, and troubleshooting
# Docs: https://cloudinit.readthedocs.io/

# --- Inside a booted VM: check status and wait for completion ---
cloud-init status --long
cloud-init status --wait

# --- Inspect boot stages, warnings, and command output logs ---
sudo less /var/log/cloud-init.log
sudo less /var/log/cloud-init-output.log
cloud-init analyze show                 # boot time breakdown per module
cloud-init analyze blame

# --- Query rendered instance metadata and user-data ---
cloud-init query --all
cloud-init query userdata
cloud-init query ds.meta_data.instance_id

# --- Validate `#cloud-config` YAML schema BEFORE booting a VM ---
cloud-init schema --config-file ./cloud_init.cfg

# --- Generate a local NoCloud seed ISO for QEMU / libvirt without Terraform ---
# Requires `cloud-localds` (cloud-image-utils) or `xorriso`:
xorriso -as mkisofs -volid cidata -joliet -rock \
  -output seed.iso user-data meta-data

# --- Re-run cloud-init from scratch on a test VM (destructive!) ---
# sudo cloud-init clean --logs --reboot
