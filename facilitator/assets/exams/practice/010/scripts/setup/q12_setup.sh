#!/bin/bash
# Question 12: Let root in a container be nobody on the node

. "$(dirname "$0")/../vm.sh"
k create namespace workshop
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: builder
  namespace: workshop
spec:
  selector:
    matchLabels:
      app: builder
  template:
    metadata:
      labels:
        app: builder
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: builder
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
timeout 90 kubectl rollout status deployment builder -n workshop --timeout=80s
