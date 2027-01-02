#!/bin/bash
# The port without protection is closed, and the node is ready

. "$(dirname "$0")/../vm.sh"
within 60 ready worker2 || exit 1
on cp1 <<'EOF'
curl -sk -m 10 -o /dev/null https://worker2:10250/healthz || exit 1
curl -s -m 10 -o /dev/null http://worker2:10255/healthz
[ $? = 7 ]
EOF
