#!/bin/bash
# Question 2: Let Pods talk to one namespace only

kubectl create namespace shopfront
kubectl create namespace orders
kubectl create namespace other
kubectl run client -n shopfront --image=busybox:1.36 --restart=Never -- sleep 86400
for n in orders other; do kubectl run web -n $n --image=nginx:1.27-alpine; kubectl expose pod web -n $n --port=80; done
kubectl wait pod client -n shopfront --for=condition=Ready --timeout=60s
for n in orders other; do kubectl wait pod web -n $n --for=condition=Ready --timeout=60s; done
