#!/bin/bash
# The setting is stored in the cluster, for upgrades and new nodes

. "$(dirname "$0")/../vm.sh"
k get configmap kubelet-config -n kube-system -o jsonpath='{.data.kubelet}' | grep -qE '^maxPods:[[:space:]]*60[[:space:]]*$'
