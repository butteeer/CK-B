#!/bin/bash
# Validate that the NetworkPolicy has correct selectors and egress rules

POLICY_NAME="api-server-policy"
NAMESPACE="api-restrict"

# Check if namespace exists
kubectl get namespace "$NAMESPACE" &> /dev/null
if [ $? -ne 0 ]; then
  echo "❌ Namespace '$NAMESPACE' not found"
  exit 1
fi

# Check if NetworkPolicy exists
kubectl get networkpolicy "$POLICY_NAME" -n "$NAMESPACE" &> /dev/null
if [ $? -ne 0 ]; then
  echo "❌ NetworkPolicy '$POLICY_NAME' not found in namespace '$NAMESPACE'"
  exit 1
fi

# Check if policy includes Egress in policyTypes
POLICY_TYPES=$(kubectl get networkpolicy "$POLICY_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.policyTypes}')
if [[ "$POLICY_TYPES" != *"Egress"* ]]; then
  echo "❌ NetworkPolicy does not include Egress in policyTypes"
  exit 1
fi

# Check if it mentions the API server, by the IP of its Service or by its own IP
SERVICE_IP=$(kubectl get svc kubernetes -n default -o jsonpath='{.spec.clusterIP}')
ENDPOINT_IP=$(kubectl get endpoints kubernetes -n default -o jsonpath='{.subsets[0].addresses[0].ip}')
if ! kubectl get networkpolicy "$POLICY_NAME" -n "$NAMESPACE" -o json | grep -qF -e "$SERVICE_IP" -e "$ENDPOINT_IP"; then
  echo "❌ NetworkPolicy does not target the API server ($SERVICE_IP or $ENDPOINT_IP)"
  exit 1
fi

# Check if pods with the label role=admin still have access
if ! kubectl exec -n "$NAMESPACE" admin-pod -- nc -z -w 3 "$SERVICE_IP" 443 &> /dev/null; then
  echo "❌ Pod 'admin-pod' cannot access the API server"
  exit 1
fi

echo "✅ NetworkPolicy '$POLICY_NAME' is correctly configured"
exit 0
