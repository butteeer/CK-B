#!/bin/bash
# Question 10: Take a password out of a Deployment

kubectl create namespace mailer
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: mailer
  namespace: mailer
spec:
  selector:
    matchLabels: {app: mailer}
  template:
    metadata:
      labels: {app: mailer}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: mailer
          image: busybox:1.36
          command: ["sleep", "86400"]
          env:
            - {name: SMTP_PASSWORD, value: tidal-otter-91}
EOF
