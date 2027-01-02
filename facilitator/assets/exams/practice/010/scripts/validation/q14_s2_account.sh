#!/bin/bash
# The kubelet has its own account, without more rights than other nodes

. "$(dirname "$0")/../vm.sh"
# The account of the kubelet and its groups. There is no answer as long as it has no valid certificate.
account=$(on worker1 <<< 'kubectl --kubeconfig /etc/kubernetes/kubelet.conf --request-timeout=10s auth whoami -o json 2> /dev/null')
has '.status.userInfo | .username == "system:node:worker1" and (.groups | index("system:nodes") != null and index("system:masters") == null)' <<< "$account" \
  && within 90 ready worker1
