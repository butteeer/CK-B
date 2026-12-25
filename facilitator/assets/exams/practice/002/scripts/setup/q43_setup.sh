#!/bin/bash
# Question 43: Try a new version on one Pod of a StatefulSet

kubectl create namespace broker
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata: {name: broker, namespace: broker}
spec: {clusterIP: None, selector: {app: broker}, ports: [{port: 80}]}
---
apiVersion: apps/v1
kind: StatefulSet
metadata: {name: broker, namespace: broker}
spec:
  replicas: 3
  podManagementPolicy: Parallel
  serviceName: broker
  selector: {matchLabels: {app: broker}}
  template:
    metadata: {labels: {app: broker}}
    spec: {containers: [{name: broker, image: 'nginx:1.26-alpine'}]}
EOF
kubectl wait pods --all -n broker --for=condition=Ready --timeout=90s
