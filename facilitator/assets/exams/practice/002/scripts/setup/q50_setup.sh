#!/bin/bash
# Question 50: Empty a node that refuses

kubectl create namespace checkout
kubectl cordon k3d-cluster-server-0
kubectl cordon k3d-cluster-agent-0
kubectl create deployment checkout -n checkout --image=nginx:1.27-alpine --replicas=2
kubectl create poddisruptionbudget checkout -n checkout --selector=app=checkout --min-available=2
kubectl rollout status deployment checkout -n checkout --timeout=60s
kubectl uncordon k3d-cluster-server-0
kubectl uncordon k3d-cluster-agent-0
