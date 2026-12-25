#!/bin/bash
# Question 41: Update manifests from an older cluster

mkdir -p /tmp/exam/manifests
kubectl create namespace intranet
kubectl create deployment intranet -n intranet --image=nginx:1.27-alpine --replicas=2
kubectl expose deployment intranet -n intranet --port=80
cat > /tmp/exam/manifests/intranet.yaml <<'EOF'
apiVersion: batch/v1beta1
kind: CronJob
metadata:
  name: clean-up
  namespace: intranet
spec:
  schedule: "15 3 * * *"
  concurrencyPolicy: Forbid
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
            - name: clean-up
              image: busybox:1.36
              command: ["echo", "done"]
---
apiVersion: policy/v1beta1
kind: PodDisruptionBudget
metadata:
  name: intranet
  namespace: intranet
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: intranet
---
apiVersion: networking.k8s.io/v1beta1
kind: Ingress
metadata:
  name: intranet
  namespace: intranet
spec:
  ingressClassName: traefik
  rules:
    - host: intranet.example
      http:
        paths:
          - path: /
            backend:
              serviceName: intranet
              servicePort: 80
EOF
