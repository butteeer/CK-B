#!/bin/bash
# Question 20: Give every Pod of a StatefulSet its own name

kubectl create namespace raft
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata: {name: members, namespace: raft}
spec:
  selector: {app: members}
  ports: [{name: http, port: 80}]
---
apiVersion: apps/v1
kind: StatefulSet
metadata: {name: members, namespace: raft}
spec:
  replicas: 3
  podManagementPolicy: Parallel
  serviceName: peers
  selector: {matchLabels: {app: members}}
  template:
    metadata: {labels: {app: members}}
    spec: {containers: [{name: member, image: 'nginx:1.27-alpine', ports: [{containerPort: 80}]}]}
EOF
kubectl run probe -n raft --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n raft --for=condition=Ready --timeout=90s
