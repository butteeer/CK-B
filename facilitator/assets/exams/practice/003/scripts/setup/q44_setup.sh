#!/bin/bash
# Question 44: Hide internal tools from the outside

kubectl create namespace office-tools
for name in website dashboard queue-admin; do kubectl create deployment $name -n office-tools --image=nginx:1.27-alpine; done
kubectl expose deployment website -n office-tools --port=8088 --target-port=80 --type=LoadBalancer
kubectl expose deployment dashboard -n office-tools --port=3000 --target-port=80 --type=NodePort
kubectl expose deployment queue-admin -n office-tools --port=15672 --target-port=80 --type=LoadBalancer
kubectl run client -n office-tools --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n office-tools --for=condition=Ready --timeout=90s
