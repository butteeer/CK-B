#!/bin/bash
# Question 10: Send two paths to two applications

kubectl create namespace store
for app in front api; do
  kubectl create configmap $app -n store --from-literal=default.conf="server { listen 80; location / { return 200 '$app'; } }"
  kubectl create deployment $app -n store --image=nginx:1.27-alpine
  kubectl patch deployment $app -n store -p '{"spec":{"template":{"spec":{"containers":[{"name":"nginx","volumeMounts":[{"name":"conf","mountPath":"/etc/nginx/conf.d"}]}],"volumes":[{"name":"conf","configMap":{"name":"'$app'"}}]}}}}'
  kubectl expose deployment $app -n store --port=80
done
kubectl run client -n store --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pod client -n store --for=condition=Ready --timeout=60s
