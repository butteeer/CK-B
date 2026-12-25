#!/bin/bash
# Question 55: Open the nodes after maintenance

kubectl cordon k3d-cluster-agent-0
kubectl taint node k3d-cluster-agent-1 maintenance=planned:NoSchedule
kubectl taint node k3d-cluster-server-0 maintenance=planned:NoExecute
kubectl create namespace harbor
kubectl create deployment harbor -n harbor --image=nginx:1.27-alpine --replicas=3
sleep 1
