#!/bin/bash
# Question 3: Find out why a running kubelet does not help

. "$(dirname "$0")/../vm.sh"
on worker2 <<'EOF'
sed -i -E 's#^( *server: .*):6443/?$#\1:6444#' /etc/kubernetes/kubelet.conf
systemctl restart kubelet
EOF
broken worker2
