#!/bin/bash
set -e

# Check if deployment exists
kubectl get deployment app-scheduling -n scheduling || {
    echo "Deployment app-scheduling not found in namespace scheduling"
    exit 1
}

# Check replicas
REPLICAS=$(kubectl get deployment app-scheduling -n scheduling -o jsonpath='{.spec.replicas}')
if [[ "$REPLICAS" != "3" ]]; then
    echo "Incorrect number of replicas. Expected 3, got $REPLICAS"
    exit 1
fi

# Check if using node affinity (not node selector)
NODE_SELECTOR=$(kubectl get deployment app-scheduling -n scheduling -o jsonpath='{.spec.template.spec.nodeSelector}')
if [[ -n "$NODE_SELECTOR" ]]; then
    echo "Deployment is using nodeSelector instead of nodeAffinity"
    exit 1
fi

# Check node affinity configuration
AFFINITY_TYPE=$(kubectl get deployment app-scheduling -n scheduling -o jsonpath='{.spec.template.spec.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution}')
if [[ -z "$AFFINITY_TYPE" ]]; then
    echo "Deployment is not using requiredDuringSchedulingIgnoredDuringExecution"
    exit 1
fi

# The node can be matched by its hostname or by its new label, but every term has to do it,
# because one matching term is enough for the scheduler
if ! jq -e '(.nodeSelectorTerms // []) | length > 0 and all(.[];
    any(.matchExpressions[]?; .operator == "In" and
        ((.key == "kubernetes.io/hostname" and .values == ["k3d-cluster-agent-1"]) or (.key == "disk" and .values == ["ssd"])))
    or any(.matchFields[]?; .operator == "In" and .key == "metadata.name" and .values == ["k3d-cluster-agent-1"]))' \
    <<< "$AFFINITY_TYPE" > /dev/null; then
    echo "Incorrect node affinity configuration. Expected a rule for the hostname k3d-cluster-agent-1 or for disk=ssd"
    exit 1
fi

echo "Node affinity validation successful"
exit 0 