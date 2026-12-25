#!/bin/bash
# Question 54: Replace one file without hiding the others

kubectl create namespace landing
kubectl create configmap start-page -n landing --from-literal=index.html='Welcome to our new site'
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: landing, namespace: landing}
spec:
  replicas: 1
  selector: {matchLabels: {app: landing}}
  template:
    metadata: {labels: {app: landing}}
    spec:
      containers:
        - name: web
          image: nginx:1.27-alpine
          volumeMounts: [{name: page, mountPath: /usr/share/nginx/html}]
      volumes: [{name: page, configMap: {name: start-page}}]
EOF
kubectl expose deployment landing -n landing --port=80
kubectl run client -n landing --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n landing --for=condition=Ready --timeout=90s
