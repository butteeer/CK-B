#!/bin/bash
# Question 4: Make a Deployment meet the restricted standard

kubectl create namespace vault
kubectl label namespace vault pod-security.kubernetes.io/enforce=restricted
kubectl create deployment signer -n vault --image=busybox:1.36 -- sleep 86400
