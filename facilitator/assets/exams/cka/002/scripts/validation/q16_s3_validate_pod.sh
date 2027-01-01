#!/bin/bash
# Validate the Pod admin-pod: what it runs, that it mounts the token of its ServiceAccount, and what it may do

NAMESPACE=cluster-admin
ACCOUNT=system:serviceaccount:cluster-admin:app-admin

fail() {
    echo "$1"
    exit 1
}

# The image can still be downloading. A Pod that doesn't restart has succeeded when its hour is over.
for _ in {1..15}; do
    POD=$(kubectl get pod admin-pod -n $NAMESPACE -o json) || fail "Pod admin-pod not found in namespace $NAMESPACE"
    STATE=$(jq -r 'if .status.phase == "Running" and all(.status.containerStatuses[]?; .ready) then "Ready" else .status.phase end' <<< "$POD")
    [[ "$STATE" == "Ready" || "$STATE" == "Succeeded" ]] && break
    sleep 2
done
[[ "$STATE" == "Ready" || "$STATE" == "Succeeded" ]] || fail "Pod admin-pod is not running"

# The names of the Secrets with a token of app-admin, for Pods that mount one of these
SECRETS=$(kubectl get secret -n $NAMESPACE -o json | jq -c '[.items[]
    | select(.type == "kubernetes.io/service-account-token"
        and .metadata.annotations["kubernetes.io/service-account.name"] == "app-admin")
    | .metadata.name]')

check_pod() {
    jq -e --argjson secrets "${SECRETS:-[]}" "$1" <<< "$POD" > /dev/null || fail "$2"
}

check_pod '.spec.serviceAccountName == "app-admin"' "Pod admin-pod doesn't use the ServiceAccount app-admin"

check_pod 'any(.spec.containers[];
    (.image | test("^(docker\\.io/)?bitnami/kubectl(:latest)?$"))
    and ([.command[]?, .args[]?] | join(" ") | test("(^|[ /])sleep 3600s?( |;|$)")))' \
    "No container runs sleep 3600 with the image bitnami/kubectl:latest"

# The volume that Kubernetes adds by itself counts as well, it is mounted in the same way
check_pod '[.spec.volumes[]?
        | select(any(.projected.sources[]?; .serviceAccountToken)
            or any(.secret.secretName, .projected.sources[]?.secret.name; . as $name | $secrets | index($name)))
        | .name] as $tokens
    | any(.spec.containers[].volumeMounts[]?; .name as $name | $tokens | index($name))' \
    "No container mounts the token of the ServiceAccount as a volume"

for action in "list pods" "get pods" "watch pods" \
    "list deployments.apps" "get deployments.apps" "watch deployments.apps" "update deployments.apps" \
    "create configmaps" "delete configmaps"; do
    kubectl auth can-i $action --as=$ACCOUNT -n $NAMESPACE -q || fail "The Pod can't $action"
done
if kubectl auth can-i create pods --as=$ACCOUNT -n $NAMESPACE -q; then
    fail "The Pod can create pods, which the question doesn't allow"
fi

echo "Pod validation successful"
exit 0
