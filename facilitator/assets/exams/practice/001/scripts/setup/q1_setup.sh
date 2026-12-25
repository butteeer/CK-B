#!/bin/bash
# Question 1: Send a fifth of the traffic to a canary

kubectl create namespace canary
cat <<'EOF' | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop-v1
  namespace: canary
spec:
  replicas: 5
  selector:
    matchLabels: {app: shop, version: v1}
  template:
    metadata:
      labels: {app: shop, version: v1}
    spec:
      containers:
        - name: app
          image: nginx:1.27-alpine
EOF
kubectl create service clusterip shop -n canary --tcp=80:80
kubectl set selector service shop -n canary app=shop
