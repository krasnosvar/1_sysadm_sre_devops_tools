# iproute2 (`ip`) - interfaces, addresses, routing, neighbors, namespaces
# Replaces deprecated net-tools (`ifconfig`, `route`, `arp`)

# --- Interfaces & link state ---
ip -br link                             # compact table: state + MAC
ip -s link show dev eth0                # RX/TX packet counters, drops, errors
sudo ip link set eth0 up
sudo ip link set eth0 down
sudo ip link set dev eth0 mtu 9000      # jumbo frames check/change
sudo ip link delete veth0               # remove stale virtual interface

# --- IPv4 / IPv6 addresses ---
ip -br -c addr                          # compact colored IP summary
ip -4 addr show dev eth0
ip -j addr show | jq '.[].addr_info'    # JSON output for automation
sudo ip addr add 192.168.50.10/24 dev eth0
sudo ip addr del 192.168.50.10/24 dev eth0

# --- Routing & policy routing ---
ip route                                # main routing table
ip -6 route
ip route get 1.1.1.1                    # exact egress interface + source IP
ip rule list                            # policy routing rules (VPNs / CNI)
ip route show table all
sudo ip route add 10.20.0.0/16 via 192.168.1.1 dev eth0
sudo ip route replace default via 192.168.1.1

# --- ARP / Neighbor cache ---
ip neigh                                # REACHABLE / STALE / FAILED states
sudo ip neigh flush dev eth0

# --- Network namespaces (containers / CNI debugging) ---
ip netns list
sudo ip netns exec myns ip -br addr
sudo nsenter -t "$(pidof nginx)" -n ip -br addr   # inspect process netns
