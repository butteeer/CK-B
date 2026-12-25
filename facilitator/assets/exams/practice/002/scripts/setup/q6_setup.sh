#!/bin/bash
# Question 6: Let only the right tier through

kubectl create namespace web
kubectl create namespace jobs
kubectl create namespace data
for n in web jobs; do kubectl run client -n $n --image=busybox:1.36 --labels=tier=backend --restart=Never -- sleep 86400; done
kubectl run db -n data --image=nginx:1.27-alpine --labels=app=db
kubectl expose pod db -n data --port=80
kubectl wait pod db -n data --for=condition=Ready --timeout=90s
