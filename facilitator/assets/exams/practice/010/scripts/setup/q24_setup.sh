#!/bin/bash
# Question 24: Let the cluster sign the certificates of the kubelets

. "$(dirname "$0")/../vm.sh"
# Nothing to prepare: kubelets of kubeadm sign their own certificate
! on cp1 <<'EOF'
echo | timeout 10 openssl s_client -connect worker1:10250 -verify_return_error -CAfile /etc/kubernetes/pki/ca.crt > /dev/null 2>&1
EOF
