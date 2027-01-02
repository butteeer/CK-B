#!/bin/bash
# All three kubelets show a certificate from the CA of the cluster

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
for node in cp1 worker1 worker2; do
  echo | timeout 10 openssl s_client -connect $node:10250 -servername $node -verify_hostname $node -verify_return_error \
    -CAfile /etc/kubernetes/pki/ca.crt > /dev/null 2>&1 || exit 1
done
EOF
