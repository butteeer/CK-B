#!/bin/bash
# Question 9: Pin an image to its digest

kubectl create namespace pinned
kubectl create deployment gateway -n pinned --image=nginx:1.27-alpine
kubectl rollout status deployment gateway -n pinned --timeout=90s
mkdir -p /tmp/exam && kubectl get pods -n pinned -l app=gateway -o jsonpath='{.items[0].status.containerStatuses[0].imageID}' | sed 's/.*@//' > /tmp/exam/.gateway-digest
