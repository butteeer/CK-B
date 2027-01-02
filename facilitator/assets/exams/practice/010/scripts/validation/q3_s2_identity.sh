#!/bin/bash
# The kubelet still signs in with its own account

. "$(dirname "$0")/../vm.sh"
# The account of the kubelet. There is no answer as long as its address of the API server is wrong.
user=$(on worker2 <<< 'kubectl --kubeconfig /etc/kubernetes/kubelet.conf --request-timeout=10s auth whoami -o jsonpath={.status.userInfo.username} 2> /dev/null')
[ "$user" = system:node:worker2 ] && within 90 ready worker2
