#!/bin/bash
# Question 11: Run an agent on every node

kubectl create namespace agents
node=$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].metadata.name}')
kubectl taint node "$node" dedicated=database:NoSchedule
