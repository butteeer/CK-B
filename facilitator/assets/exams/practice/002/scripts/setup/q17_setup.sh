#!/bin/bash
# Question 17: Repair an autoscaler that does nothing

kubectl create namespace media
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: thumbnails, namespace: media}
spec:
  replicas: 1
  selector: {matchLabels: {app: thumbnails}}
  template:
    metadata: {labels: {app: thumbnails}}
    spec:
      containers:
        - name: thumbnails
          image: nginx:1.27-alpine
---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata: {name: thumbnails, namespace: media}
spec:
  scaleTargetRef: {apiVersion: apps/v1, kind: Deployment, name: thumbnail}
  minReplicas: 2
  maxReplicas: 5
  metrics:
    - type: Resource
      resource: {name: cpu, target: {type: Utilization, averageUtilization: 70}}
EOF
