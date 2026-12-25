#!/bin/bash
# Question 3: Stop a container from being killed

mkdir -p /tmp/exam/importer
kubectl create namespace imports
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: importer
  namespace: imports
spec:
  selector:
    matchLabels: {app: importer}
  template:
    metadata:
      labels: {app: importer}
    spec:
      containers:
        - name: importer
          image: busybox:1.36
          command: ["sh", "-c", "set -o pipefail; head -c 60000000 /dev/zero | tail -c 60000000 | wc -c && sleep 86400"]
          resources:
            requests: {memory: 16Mi}
            limits: {memory: 24Mi}
EOF
