#!/bin/bash
# Question 51: Offer an application on an external address

kubectl create namespace kiosk
kubectl create deployment kiosk -n kiosk --image=nginx:1.27-alpine --replicas=3
kubectl run client -n kiosk --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n kiosk --for=condition=Ready --timeout=90s
