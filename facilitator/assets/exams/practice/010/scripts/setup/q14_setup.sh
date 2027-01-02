#!/bin/bash
# Question 14: Give a node its identity back

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
systemctl stop kubelet
rm -f /var/lib/kubelet/pki/kubelet-client-*
systemctl start kubelet
EOF
broken worker1
