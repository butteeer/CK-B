#!/bin/bash
# Question 48: Switch all visitors to the new version at once

kubectl create namespace forum
for color in blue green; do
kubectl apply -f - <<EOF
apiVersion: v1
kind: ConfigMap
metadata: {name: page-$color, namespace: forum}
data: {index.html: "This is the $color forum"}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: forum-$color, namespace: forum}
spec:
  replicas: 2
  selector: {matchLabels: {app: forum, color: $color}}
  template:
    metadata: {labels: {app: forum, color: $color}}
    spec:
      containers: [{name: web, image: 'nginx:1.27-alpine', volumeMounts: [{name: page, mountPath: /usr/share/nginx/html}]}]
      volumes: [{name: page, configMap: {name: page-$color}}]
EOF
done
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Service
metadata: {name: forum, namespace: forum}
spec: {selector: {app: forum, color: blue}, ports: [{port: 80}]}
EOF
kubectl run client -n forum --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n forum --for=condition=Ready --timeout=90s
