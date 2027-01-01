#!/bin/bash
# All of them are in the range, and no two overlap

python3 - <<'EOF'
import ipaddress, itertools, sys
networks = [ipaddress.ip_network(line.split()[1]) for line in open("/tmp/exam/subnets.txt") if line.split()]
if len(networks) != 4:
    sys.exit("There are not four networks")
for network in networks:
    if not network.subnet_of(ipaddress.ip_network("10.40.8.0/22")):
        sys.exit(f"{network} is not in 10.40.8.0/22")
for one, other in itertools.combinations(networks, 2):
    if one.overlaps(other):
        sys.exit(f"{one} and {other} overlap")
EOF
