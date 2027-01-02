#!/bin/bash
# Question 2: Repair a node that uses swap

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
swapoff -a
fallocate -l 256M /swapfile && chmod 600 /swapfile
mkswap /swapfile && swapon /swapfile || exit 1
grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
systemctl daemon-reload
systemctl restart kubelet
EOF
broken worker1
