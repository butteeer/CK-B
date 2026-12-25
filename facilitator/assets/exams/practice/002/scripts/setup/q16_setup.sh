#!/bin/bash
# Question 16: Scale up quickly and down slowly

kubectl create namespace tickets
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: tickets, namespace: tickets}
spec:
  replicas: 2
  selector: {matchLabels: {app: tickets}}
  template:
    metadata: {labels: {app: tickets}}
    spec:
      containers:
        - name: tickets
          image: nginx:1.27-alpine
          resources: {requests: {cpu: 50m, memory: 32Mi}}
EOF
