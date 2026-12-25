#!/bin/bash
# Validate that restricted pod cannot access API server

NAMESPACE="api-restrict"
POD_NAME="restricted-pod"

# Check if namespace exists
kubectl get namespace $NAMESPACE &> /dev/null
if [ $? -ne 0 ]; then
  echo "❌ Namespace '$NAMESPACE' not found"
  exit 1
fi

# Check if pod exists
kubectl get pod $POD_NAME -n $NAMESPACE &> /dev/null
if [ $? -ne 0 ]; then
  echo "❌ Pod '$POD_NAME' not found in namespace '$NAMESPACE'"
  exit 1
fi

# Check if pod has the right label
POD_LABEL=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.metadata.labels.role}')
if [ "$POD_LABEL" != "restricted" ]; then
  echo "❌ Pod '$POD_NAME' does not have label 'role=restricted'"
  exit 1
fi

# The test needs a running pod, otherwise it would fail for another reason
if ! kubectl exec -n $NAMESPACE $POD_NAME -- true &> /dev/null; then
  echo "❌ Pod '$POD_NAME' is not running"
  exit 1
fi

# Test if the pod can access the API server, through its Service and directly
SERVICE_IP=$(kubectl get service kubernetes -n default -o jsonpath='{.spec.clusterIP}')
ENDPOINT_IP=$(kubectl get endpoints kubernetes -n default -o jsonpath='{.subsets[0].addresses[0].ip}')
ENDPOINT_PORT=$(kubectl get endpoints kubernetes -n default -o jsonpath='{.subsets[0].ports[0].port}')

if kubectl exec -n $NAMESPACE $POD_NAME -- nc -z -w 3 "$SERVICE_IP" 443 &> /dev/null \
  || kubectl exec -n $NAMESPACE $POD_NAME -- nc -z -w 3 "$ENDPOINT_IP" "$ENDPOINT_PORT" &> /dev/null; then
  echo "❌ Restricted pod can access API server when it should be blocked"
  exit 1
fi

echo "✅ Restricted pod correctly blocked from accessing API server"
exit 0 