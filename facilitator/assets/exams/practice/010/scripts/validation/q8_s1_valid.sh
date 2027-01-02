#!/bin/bash
# kubeadm accepts the new file without a warning about its version

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
cd /home/candidate && grep -q '^apiVersion: *"\?kubeadm.k8s.io/v1beta4' kubeadm-new.yaml || exit 1
! grep -q 'kubeadm.k8s.io/v1beta3' kubeadm-new.yaml && kubeadm config validate --config kubeadm-new.yaml > /dev/null 2>&1
EOF
