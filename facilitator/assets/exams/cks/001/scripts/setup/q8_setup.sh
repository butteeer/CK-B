#!/bin/bash
# Setup for Question 8: API Server Access Restriction

# Create namespace if it doesn't exist
kubectl create namespace api-restrict 2>/dev/null || true

# Create a ConfigMap containing the addresses of the API server for reference
SERVICE_IP=$(kubectl get service kubernetes -n default -o jsonpath='{.spec.clusterIP}')
ENDPOINT=$(kubectl get endpoints kubernetes -n default -o jsonpath='{.subsets[0].addresses[0].ip}:{.subsets[0].ports[0].port}')
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: api-server-info
  namespace: api-restrict
data:
  api-server-ip: "$SERVICE_IP"
  api-server-port: "443"
  api-server-endpoint: "$ENDPOINT"
EOF

# Create a pod to test API server access
kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: api-tester
  namespace: api-restrict
spec:
  containers:
  - name: curl
    image: curlimages/curl:7.78.0
    command: ["sleep", "3600"]
EOF

echo "Setup completed for Question 8"
exit 0 