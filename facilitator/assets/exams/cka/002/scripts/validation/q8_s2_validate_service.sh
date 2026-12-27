#!/bin/bash
set -e

# Check if service exists
kubectl get service web-svc -n stateful || {
    echo "Service web-svc not found in namespace stateful"
    exit 1
}

# Check if it's a headless service
CLUSTER_IP=$(kubectl get service web-svc -n stateful -o jsonpath='{.spec.clusterIP}')
if [[ "$CLUSTER_IP" != "None" ]]; then
    echo "Service is not headless. ClusterIP should be None, got $CLUSTER_IP"
    exit 1
fi

# Check that the service selects the StatefulSet's pods, whatever label they use
POD_LABELS=$(kubectl get statefulset web -n stateful -o json | jq -c '.spec.template.metadata.labels // {}') || true
if [[ -z "$POD_LABELS" ]]; then
    echo "StatefulSet web not found in namespace stateful, so the service has no pods to select"
    exit 1
fi

SELECTOR=$(kubectl get service web-svc -n stateful -o json | jq -c '.spec.selector // {}')
if ! jq -en --argjson selector "$SELECTOR" --argjson labels "$POD_LABELS" \
    '($selector | length > 0) and ($selector | to_entries | all(.value == $labels[.key]))' > /dev/null; then
    echo "Service selector does not match the StatefulSet's pod labels. Selector: $SELECTOR, pod labels: $POD_LABELS"
    exit 1
fi

# Check ports
PORT=$(kubectl get service web-svc -n stateful -o jsonpath='{.spec.ports[0].port}')
if [[ "$PORT" != "80" ]]; then
    echo "Incorrect port. Expected 80, got $PORT"
    exit 1
fi

# # Verify DNS records exist for pods
# for i in {0..2}; do
#     nslookup web-$i.web-svc.stateful.svc.cluster.local 2>/dev/null || {
#         echo "DNS record for web-$i.web-svc.stateful.svc.cluster.local not found"
#         exit 1
#     }
# done

echo "Headless service validation successful"
exit 0 