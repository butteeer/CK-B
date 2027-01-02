#!/bin/bash
# worker1 is ready and starts new Pods

. "$(dirname "$0")/../vm.sh"
# The account of the kubelet and its groups. There is no answer as long as it has no valid certificate.
account=$(on worker1 <<< 'kubectl --kubeconfig /etc/kubernetes/kubelet.conf --request-timeout=10s auth whoami -o json 2> /dev/null')
[ -n "$account" ] && within 90 ready worker1 && test_pod worker1
