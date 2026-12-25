#!/bin/bash
# Question 3: Keep enough Pods running during maintenance

kubectl create namespace checkout
cat <<'EOF' | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout
  namespace: checkout
spec:
  replicas: 3
  selector:
    matchLabels: {app: checkout}
  template:
    metadata:
      labels: {app: checkout}
    spec:
      containers:
        - name: app
          image: nginx:1.27-alpine
EOF
