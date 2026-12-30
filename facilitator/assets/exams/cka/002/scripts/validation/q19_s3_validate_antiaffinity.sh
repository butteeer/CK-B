#!/bin/bash
set -e

# Get pod nodes
HIGH_NODE=$(kubectl get pod high-priority -n scheduling -o jsonpath='{.spec.nodeName}')
LOW_NODE=$(kubectl get pod low-priority -n scheduling -o jsonpath='{.spec.nodeName}')

# Check if pods are on different nodes
if [[ "$HIGH_NODE" == "$LOW_NODE" ]]; then
    echo "Pods are scheduled on the same node: $HIGH_NODE"
    exit 1
fi

# A required rule in one of the pods keeps both apart, the scheduler respects it for the other one too
if ! kubectl get pod high-priority low-priority -n scheduling -o json | jq -e 'any(
    .items[].spec.affinity.podAntiAffinity.requiredDuringSchedulingIgnoredDuringExecution[]?;
    .topologyKey == "kubernetes.io/hostname")' > /dev/null; then
    echo "No pod has a required pod anti-affinity with the topology key kubernetes.io/hostname"
    exit 1
fi

echo "Anti-affinity validation successful"
exit 0 