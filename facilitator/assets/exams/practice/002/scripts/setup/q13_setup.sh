#!/bin/bash
# Question 13: Undo a failed release

kubectl create namespace release
kubectl create deployment portal -n release --image=nginx:1.27-alpine --replicas=3
kubectl rollout status deployment portal -n release --timeout=90s
kubectl set image deployment portal -n release nginx=nginx:1.27-alpnie
