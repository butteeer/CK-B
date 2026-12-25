#!/bin/bash
# Question 26: Bring a shop back online

kubectl create namespace shop
kubectl create secret generic shop-db -n shop --from-literal=username=shop --from-literal=password=$(openssl rand -hex 8)
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: shop-web, namespace: shop}
spec:
  replicas: 2
  selector: {matchLabels: {app: shop-web}}
  template:
    metadata: {labels: {app: shop-web}}
    spec:
      containers:
        - name: web
          image: nginx:1.27-alpine
          readinessProbe: {httpGet: {path: /, port: 8080}, periodSeconds: 3}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: shop-api, namespace: shop}
spec:
  replicas: 1
  selector: {matchLabels: {app: shop-api}}
  template:
    metadata: {labels: {app: shop-api}}
    spec:
      containers:
        - name: api
          image: nginx:1.27-alpin
          env: [{name: DB_PASSWORD, valueFrom: {secretKeyRef: {name: shop-db, key: pasword}}}]
---
apiVersion: v1
kind: Service
metadata: {name: shop-web, namespace: shop}
spec: {selector: {app: shop-web}, ports: [{port: 80}]}
---
apiVersion: v1
kind: Service
metadata: {name: shop-api, namespace: shop}
spec: {selector: {app: shop-api}, ports: [{port: 80, targetPort: 8081}]}
EOF
kubectl run client -n shop --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pod client -n shop --for=condition=Ready --timeout=60s
