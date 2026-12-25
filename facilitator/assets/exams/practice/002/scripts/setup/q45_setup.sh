#!/bin/bash
# Question 45: Place Pods without the scheduler

kubectl create namespace night
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: report, namespace: night, labels: {app: report, team: finance}}
spec:
  schedulerName: night-scheduler
  containers: [{name: report, image: 'busybox:1.36', command: [sleep, '86400']}]
EOF
