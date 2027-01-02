#!/bin/bash
# Question 10: Filter system calls on a whole node

. "$(dirname "$0")/../vm.sh"
k create namespace legacy
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reports
  namespace: legacy
spec:
  selector:
    matchLabels:
      app: reports
  template:
    metadata:
      labels:
        app: reports
    spec:
      nodeSelector:
        kubernetes.io/hostname: worker1
      terminationGracePeriodSeconds: 1
      containers:
      - name: reports
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
timeout 90 kubectl rollout status deployment reports -n legacy --timeout=80s
