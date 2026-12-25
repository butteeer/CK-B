#!/bin/bash
# Question 5: Use a disk that belongs to one node

kubectl create namespace edge
node=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o name | sort | head -1)
kubectl label "$node" disk=fast
