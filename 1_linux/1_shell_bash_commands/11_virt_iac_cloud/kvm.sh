# KVM / QEMU / libvirt command reference
# Copy-paste snippets only - not an executable script.
#
# Turnkey local KVM + OpenTofu stands (multi-VM K3s cluster, 3 standalone
# Linux VMs with PostgreSQL/MinIO/Gitea/Grafana, and SRE incident drills):
#   https://github.com/krasnosvar/5_devops_sre_knowledgebase/tree/main/0_lab_setup/06_turnkey_stands
# Step-by-step KVM + libvirt + cloud-init theory and exercises:
#   https://github.com/krasnosvar/5_devops_sre_knowledgebase/tree/main/0_lab_setup/02_local_vms/linux_kvm

# Useful background links:
# https://khashtamov.com/ru/kvm-setup-server/
# https://eax.me/kvm/
# https://www.linux-kvm.org/page/Main_Page

# ---------------------------------------------------------------------------
# 1. Install KVM & libvirt packages
# ---------------------------------------------------------------------------
# Debian / Ubuntu
sudo apt install -y qemu-kvm libvirt-daemon-system libvirt-clients \
  virtinst virt-manager virt-viewer libosinfo-bin

# Fedora / RHEL
sudo dnf install -y qemu-kvm libvirt libvirt-daemon-kvm virt-install \
  virt-manager virt-viewer libguestfs-tools

sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt,kvm "$USER"

# Standard libvirt paths:
#   /var/lib/libvirt/boot/   - ISO images for guest installation
#   /var/lib/libvirt/images/ - guest qcow2/raw disk volumes
#   /var/log/libvirt/        - hypervisor and guest logs
#   /etc/libvirt/            - network and domain XML definitions

# ---------------------------------------------------------------------------
# 2. Provision a VM with virt-install
# ---------------------------------------------------------------------------
# List supported --os-variant identifiers:
osinfo-query os

sudo virt-install \
  --connect qemu:///system \
  --virt-type kvm \
  --name rocky9-test \
  --ram 2048 \
  --vcpus 2 \
  --os-variant rocky9 \
  --cdrom "$HOME/Downloads/Rocky-9-latest-x86_64-minimal.iso" \
  --network network=default,model=virtio \
  --graphics vnc \
  --disk path=/var/lib/libvirt/images/rocky9-test.qcow2,size=20,bus=virtio,format=qcow2

# ---------------------------------------------------------------------------
# 3. VM lifecycle management (virsh)
# ---------------------------------------------------------------------------
virsh -c qemu:///system list
virsh -c qemu:///system list --all
virsh -c qemu:///system dominfo rocky9-test

# Print names of running VMs:
virsh list --name

# Print IP addresses of all running VMs:
for vm in $(virsh list --name); do
  [ -n "$vm" ] && virsh domifaddr "$vm"
done

virsh start rocky9-test
virsh reboot rocky9-test
virsh shutdown rocky9-test
virsh destroy rocky9-test        # hard power-off
virsh edit rocky9-test           # edit domain XML
virsh console rocky9-test        # serial console (exit with Ctrl+])

# Gracefully shut down all running VMs:
for vm in $(virsh -c qemu:///system list --name); do
  [ -n "$vm" ] && virsh -c qemu:///system shutdown "$vm"
done

# Inspect virtual disk metadata (run only while VM is shut off or with -U):
sudo qemu-img info -U /var/lib/libvirt/images/rocky9-test.qcow2

# ---------------------------------------------------------------------------
# 4. KVM networking (default NAT & port forwarding)
# ---------------------------------------------------------------------------
virsh net-list --all
virsh domifaddr --domain rocky9-test

# Recreate and start the default NAT network (192.168.122.0/24) if missing:
# cat /usr/share/libvirt/networks/default.xml
# <network>
#   <name>default</name>
#   <forward mode='nat'/>
#   <bridge name='virbr0' stp='on' delay='0'/>
#   <ip address='192.168.122.1' netmask='255.255.255.0'>
#     <dhcp>
#       <range start='192.168.122.2' end='192.168.122.254'/>
#     </dhcp>
#   </ip>
# </network>
sudo virsh net-define /usr/share/libvirt/networks/default.xml
sudo virsh net-autostart default
sudo virsh net-start default

# Example DNAT port forward from host :5555 to guest 192.168.122.132:22:
sudo iptables -t nat -A PREROUTING -p tcp -d 10.104.20.228 --dport 5555 \
  -j DNAT --to-destination 192.168.122.132:22
sudo iptables -A FORWARD -i enp3s0 -d 192.168.122.132 -p tcp --dport 22 \
  -j ACCEPT

# ---------------------------------------------------------------------------
# 5. KVM disks (create, attach, resize)
# ---------------------------------------------------------------------------
# qcow2 supports thin provisioning, backing images, snapshots, and encryption:
sudo qemu-img create -f qcow2 \
  /var/lib/libvirt/images/ubuntu-box1-disk1-5G.qcow2 5G

# Raw preallocated image:
sudo qemu-img create -f raw \
  /var/lib/libvirt/images/ubuntu-box1-disk1-5G.raw 5G

# Attach disk persistently to a guest as /dev/vdb:
sudo virsh attach-disk ubuntu-box1 \
  --source /var/lib/libvirt/images/ubuntu-box1-disk1-5G.qcow2 \
  --target vdb \
  --subdriver qcow2 \
  --cache none \
  --persistent

# Resize an existing VM disk image (+10G) while the VM is powered off:
sudo virsh -c qemu:///system domblklist ubuntu-box1
sudo qemu-img info /var/lib/libvirt/images/ubuntu-box1.qcow2
sudo qemu-img resize /var/lib/libvirt/images/ubuntu-box1.qcow2 +10G

# ---------------------------------------------------------------------------
# 6. Serial console & backup helpers
# ---------------------------------------------------------------------------
# Enable ttyS0 serial console inside an RHEL/Fedora guest for `virsh console`:
#   sudo grubby --update-kernel=ALL --args="console=ttyS0"
#   sudo reboot

# Offline backup of VM XML definition and disk image:
sudo virsh dumpxml rocky9-test > /mnt/backup/images/rocky9-test.xml
sudo rsync -vuarP /var/lib/libvirt/images/rocky9-test.qcow2 \
  /mnt/backup/images/

# Poll hostname over SSH across running NAT guests:
for ip in $(
  for vm in $(virsh list --name); do
    [ -n "$vm" ] && virsh domifaddr "$vm" \
      | grep -Eo '([0-9]{1,3}\.){3}[0-9]{1,3}'
  done
); do
  ssh "lab@${ip}" 'hostname'
done

# ---------------------------------------------------------------------------
# 7. Troubleshooting OpenTofu / Terraform libvirt permission errors
# ---------------------------------------------------------------------------
# When libvirtd SELinux/AppArmor dynamic relabeling blocks custom pool paths,
# prefer placing the pool under /var/lib/libvirt/images/<pool> first. Only on
# isolated disposable lab hosts if dynamic security still blocks qemu:
#   echo 'security_driver = "none"' | sudo tee -a /etc/libvirt/qemu.conf
#   sudo systemctl restart libvirtd
