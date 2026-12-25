#!/bin/bash
# Question 29: Separate two teams in one cluster

for team in team-red team-blue; do
kubectl create namespace $team
kubectl create deployment web -n $team --image=nginx:1.27-alpine
kubectl expose deployment web -n $team --port=80
kubectl run client -n $team --image=busybox:1.36 -- sleep 86400
done
for team in team-red team-blue; do kubectl wait pods --all -n $team --for=condition=Ready --timeout=90s; done
