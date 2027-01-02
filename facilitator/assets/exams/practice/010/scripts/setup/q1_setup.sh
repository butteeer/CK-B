#!/bin/bash
# Question 1: Bring a node back, also after a restart

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
systemctl disable --now kubelet
systemctl mask kubelet
EOF
broken worker1
