#!/bin/bash
# Question 61: Give a Service a second name with CoreDNS

# CK-B restores CoreDNS from this copy before the next question
kubectl get configmap coredns -n kube-system -o json | jq '{apiVersion, kind, metadata: {name: "coredns-original", namespace: "kube-system"}, data}' | kubectl apply -f -
kubectl create namespace dns-alias --dry-run=client -o yaml | kubectl apply -f -
kubectl create deployment shop -n dns-alias --image=nginx
kubectl expose deployment shop -n dns-alias --port=80
kubectl run probe -n dns-alias --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n dns-alias --for=condition=Ready --timeout=90s

echo "Setup completed for Question 61"
