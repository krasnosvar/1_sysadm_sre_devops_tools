# ss (socket statistics - replaces deprecated netstat)

# --- Listening TCP and UDP ports with owning PID/process ---
sudo ss -tulnp

# --- Active established TCP sessions with timers & socket memory ---
ss -tnpo state established

# --- Filter by port or peer subnet (BPF-like filter syntax, very fast) ---
ss -at '( dport = :443 or sport = :443 )'
ss -tn dst 10.0.0.0/8
ss -tn state time-wait | wc -l

# --- Summary of socket counts (spot ephemeral port exhaustion / leaks) ---
ss -s

# --- Count connections per TCP state ---
ss -tan | awk 'NR>1 {count[$1]++} END {for (s in count) print count[s], s}' \
  | sort -rn

# --- Top remote client IPs connected to local port 443 ---
ss -tn state established '( sport = :443 )' \
  | awk 'NR>1 {split($4, a, ":"); count[a[1]]++} END {for (ip in count) print count[ip], ip}' \
  | sort -rn | head -n 20

# --- Internal TCP congestion / RTT / cwnd / retransmits per connection ---
ss -ti state established
