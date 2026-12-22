# ethtool - NIC link state, speed, ring buffers, offloads, driver stats

# --- Link status, negotiated speed, duplex ---
ethtool eth0
ethtool -i eth0                         # kernel driver, firmware, PCI bus ID

# --- Hardware & driver packet drop/CRC error counters ---
ethtool -S eth0 | grep -Ei 'err|drop|miss|fifo|crc|fail'

# --- Ring buffer sizes (increase RX ring on high-PPS packet drops) ---
ethtool -g eth0
sudo ethtool -G eth0 rx 4096 tx 4096

# --- Offload flags (TSO / GSO / GRO / checksum) ---
ethtool -k eth0 | grep -E 'segmentation|generic-receive|tx-checksumming'

# --- Multi-queue RSS channels (IRQ scaling across CPU cores) ---
ethtool -l eth0

# --- Optical SFP/QSFP transceiver DOM telemetry (temperature, dBm power) ---
sudo ethtool -m eth0

# --- Blink physical NIC port LED for 15 seconds in server rack ---
sudo ethtool --identify eth0 15
