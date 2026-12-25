#!/bin/bash
# Question 21: Find out why every third request fails

kubectl create namespace storefront
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: cart, namespace: storefront}
spec:
  replicas: 2
  selector: {matchLabels: {app: cart, part: web}}
  template:
    metadata: {labels: {app: cart, part: web}}
    spec: {containers: [{name: web, image: 'nginx:1.27-alpine'}]}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: cart-import, namespace: storefront}
spec:
  replicas: 1
  selector: {matchLabels: {app: cart, part: import}}
  template:
    metadata: {labels: {app: cart, part: import}}
    spec: {containers: [{name: import, image: 'busybox:1.36', command: [sleep, '86400']}]}
---
apiVersion: v1
kind: Service
metadata: {name: cart, namespace: storefront}
spec:
  selector: {app: cart}
  ports: [{port: 80}]
EOF
kubectl run client -n storefront --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n storefront --for=condition=Ready --timeout=90s
