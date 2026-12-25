#!/bin/bash
# Only Pods of DaemonSets are left on the node

[ "$(kubectl get node k3d-cluster-agent-1 -o jsonpath='{.spec.unschedulable}')" = true ] || exit 1
pods=$(kubectl get pods -A --field-selector spec.nodeName=k3d-cluster-agent-1 -o json) || exit 1
jq -e 'all(.items[]; .status.phase == "Succeeded" or any(.metadata.ownerReferences[]?; .kind == "DaemonSet"))' <<< "$pods"
