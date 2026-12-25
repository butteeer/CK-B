#!/bin/bash
# Question 37: Repair a Kustomize overlay

mkdir -p /tmp/exam/kustomize/base /tmp/exam/kustomize/overlays/production
cd /tmp/exam/kustomize
cat > base/deployment.yaml <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: web
          image: nginx:1.26-alpine
EOF
cat > base/service.yaml <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector:
    app: web
  ports:
    - port: 80
EOF
cat > base/kustomization.yaml <<'EOF'
resources:
  - deployment.yaml
  - service.yaml
EOF
cat > overlays/production/replicas.yaml <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: webserver
spec:
  replicas: 3
EOF
cat > overlays/production/kustomization.yaml <<'EOF'
namespace: web-production
resources:
  - ../base
patches:
  - path: replicas.yaml
EOF
find base -type f -exec md5sum {} + > /tmp/exam/.kustomize-base
kubectl create namespace web-production
