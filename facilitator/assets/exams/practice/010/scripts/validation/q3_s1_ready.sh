#!/bin/bash
# worker2 is ready and starts new Pods

. "$(dirname "$0")/../vm.sh"
# The account of the kubelet. There is no answer as long as its address of the API server is wrong.
user=$(on worker2 <<< 'kubectl --kubeconfig /etc/kubernetes/kubelet.conf --request-timeout=10s auth whoami -o jsonpath={.status.userInfo.username} 2> /dev/null')
[ -n "$user" ] && within 90 ready worker2 && test_pod worker2
