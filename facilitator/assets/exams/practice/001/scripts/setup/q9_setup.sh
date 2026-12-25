#!/bin/bash
# Question 9: Empty a node for maintenance

kubectl create namespace maintenance
node=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o name | sort | tail -1)
kubectl label "$node" maintenance=planned
cat <<'EOF' | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: maintenance
spec:
  replicas: 4
  selector:
    matchLabels: {app: api}
  template:
    metadata:
      labels: {app: api}
    spec:
      containers:
        - name: app
          image: nginx:1.27-alpine
EOF
kubectl rollout status deployment api -n maintenance --timeout=90s
