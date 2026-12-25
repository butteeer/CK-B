#!/bin/bash
# Question 26: Take away the access to the node

kubectl create namespace agents
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: inventory, namespace: agents}
spec:
  replicas: 1
  selector: {matchLabels: {app: inventory}}
  template:
    metadata: {labels: {app: inventory}}
    spec:
      hostNetwork: true
      hostPID: true
      hostIPC: true
      terminationGracePeriodSeconds: 1
      containers:
        - name: inventory
          image: busybox:1.36
          command: [sh, -c, 'while true; do echo "list sent"; sleep 3600; done']
          securityContext: {privileged: true, runAsUser: 0}
          volumeMounts: [{name: node, mountPath: /node}]
      volumes: [{name: node, hostPath: {path: /}}]
EOF
kubectl rollout status deployment inventory -n agents --timeout=60s
