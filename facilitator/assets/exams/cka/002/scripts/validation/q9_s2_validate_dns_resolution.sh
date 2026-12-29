#!/bin/bash
# The ConfigMap supplies the names that the Pod dns-test looks up

pod=$(kubectl get pod dns-test -n dns-debug -o json) || {
    echo "Pod dns-test not found in namespace dns-debug"
    exit 1
}
config=$(kubectl get configmap dns-config -n dns-debug -o json) || {
    echo "ConfigMap dns-config not found in namespace dns-debug"
    exit 1
}

if ! jq -e '.data.SHORT_NAME == "web-svc" and .data.FULL_NAME == "web-svc.dns-debug.svc.cluster.local"' <<< "$config" > /dev/null; then
    echo "ConfigMap dns-config does not have the right values for SHORT_NAME and FULL_NAME"
    exit 1
fi

# Either all keys at once, or each key on its own
if ! jq -e '.spec.containers[0]
    | any(.envFrom[]?; .configMapRef.name == "dns-config" and ((.prefix // "") == ""))
      or (. as $c | all("SHORT_NAME", "FULL_NAME"; . as $key
        | any($c.env[]?; .name == $key and .valueFrom.configMapKeyRef.name == "dns-config" and .valueFrom.configMapKeyRef.key == $key)))' \
    <<< "$pod" > /dev/null; then
    echo "Pod dns-test does not get SHORT_NAME and FULL_NAME from the ConfigMap dns-config"
    exit 1
fi

if ! jq -e '.status.phase == "Running" and all(.status.containerStatuses[]; .ready)' <<< "$pod" > /dev/null; then
    echo "Pod dns-test is not running"
    exit 1
fi

for name in SHORT_NAME FULL_NAME; do
    kubectl exec dns-test -n dns-debug -- sh -c "wget -T 10 -qO- http://\$$name" > /dev/null || {
        echo "Pod dns-test cannot reach the service with $name"
        exit 1
    }
done

echo "DNS resolution validation successful"
exit 0
