#!/bin/bash
# Question 10: Block outgoing traffic but keep DNS

kubectl create namespace locked-down
kubectl run client -n locked-down --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pod client -n locked-down --for=condition=Ready --timeout=60s
