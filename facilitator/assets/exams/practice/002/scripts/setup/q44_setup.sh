#!/bin/bash
# Question 44: Start a helper before the application

kubectl create namespace gateway-client
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: client, namespace: gateway-client}
spec:
  replicas: 1
  selector: {matchLabels: {app: client}}
  template:
    metadata: {labels: {app: client}}
    spec: {containers: [{name: client, image: 'nginx:1.27-alpine'}]}
EOF
