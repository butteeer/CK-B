#!/bin/bash
# The scheduler signs in with its own account, for at least 30 more days

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
file=/etc/kubernetes/scheduler.conf
[ "$(kubectl --kubeconfig $file --request-timeout=10s auth whoami -o jsonpath='{.status.userInfo.username}' 2> /dev/null)" = system:kube-scheduler ] || exit 1
kubectl --kubeconfig $file config view --raw --minify -o jsonpath='{.users[0].user.client-certificate-data}' | base64 -d \
  | openssl x509 -noout -checkend $((30 * 86400)) > /dev/null
EOF
