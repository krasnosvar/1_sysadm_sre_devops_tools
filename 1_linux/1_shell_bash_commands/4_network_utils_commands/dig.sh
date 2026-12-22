# dig (DNS lookup & troubleshooting - bind-utils / dnsutils)

# --- Fast lookups ---
dig +short example.com A
dig +short example.com AAAA
dig +short example.com MX
dig +short example.com TXT
dig +short -x 1.1.1.1                   # reverse PTR lookup

# --- Query specific resolver (bypass local systemd-resolved / /etc/resolv.conf)
dig @1.1.1.1 example.com A +noall +answer
dig @8.8.8.8 example.com NS +noall +answer

# --- Full delegation trace from root servers (spot broken NS / glue records)
dig +trace example.com

# --- Check TTL, authoritative flag (aa), and response latency ---
dig example.com +noall +answer +stats +comments

# --- DNS over TCP (verify firewall allows TCP/53 for large DNSSEC/TXT replies)
dig +tcp @1.1.1.1 example.com TXT

# --- Verify DNSSEC validation chain (`ad` flag in header) ---
dig +dnssec @1.1.1.1 cloudflare.com A

# --- Compare local systemd-resolved cache vs upstream ---
resolvectl status
resolvectl query example.com
sudo resolvectl flush-caches
