#!/bin/bash
# Question 27: Find out why a Deployment has no Pods

kubectl create namespace render
kubectl create quota team-limit -n render --hard=limits.memory=384Mi,requests.memory=384Mi
kubectl create deployment render -n render --image=nginx:1.27-alpine --replicas=3
sleep 2
