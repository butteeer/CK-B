#!/bin/bash
# Question 28: Find a place for a Pending Pod

kubectl label node k3d-cluster-agent-0 k3d-cluster-agent-1 memory=large
kubectl taint node k3d-cluster-agent-1 reserved=database:NoSchedule
kubectl create namespace cache
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: cache, namespace: cache}
spec:
  replicas: 2
  selector: {matchLabels: {app: cache}}
  template:
    metadata: {labels: {app: cache}}
    spec:
      nodeSelector: {memory: large}
      affinity:
        podAntiAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            - labelSelector: {matchLabels: {app: cache}}
              topologyKey: kubernetes.io/hostname
      containers: [{name: cache, image: 'registry.k8s.io/pause:3.9'}]
EOF
