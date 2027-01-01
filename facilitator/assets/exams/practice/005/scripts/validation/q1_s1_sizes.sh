#!/bin/bash
# Every team has the smallest network that is large enough

python3 - <<'EOF'
import ipaddress, sys
need = {"office": 400, "lab": 200, "guests": 100, "servers": 50}
found = {}
for line in open("/tmp/exam/subnets.txt"):
    if line.split():
        name, network = line.split()
        found[name] = ipaddress.ip_network(network)  # Refuses addresses inside a network
for name, hosts in need.items():
    if name not in found:
        sys.exit(f"{name} is missing")
    size = found[name].num_addresses - 2
    if not hosts <= size or (size + 2) // 2 - 2 >= hosts:
        sys.exit(f"{found[name]} has the wrong size for {name}")
EOF
