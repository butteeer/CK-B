#!/bin/bash
# The setting is stored in the cluster, and the nodes are ready

. "$(dirname "$0")/../vm.sh"
k get configmap kubelet-config -n kube-system -o jsonpath='{.data.kubelet}' | grep -qE '^serverTLSBootstrap:[[:space:]]*true[[:space:]]*$' || exit 1
all_ready() { for node in cp1 worker1 worker2; do ready $node || return 1; done; }
within 60 all_ready
