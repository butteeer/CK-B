#!/bin/bash
# Question 1: Repair name resolution in the cluster

kubectl create namespace lookup
kubectl run probe -n lookup --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl patch service kube-dns -n kube-system -p '{"spec":{"selector":{"k8s-app":"coredns"}}}'
kubectl wait pod probe -n lookup --for=condition=Ready --timeout=60s
