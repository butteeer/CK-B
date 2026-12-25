#!/bin/bash
# Question 33: Correct a manifest with KubeLinter

mkdir -p /tmp/exam/lint
kubectl create namespace feedback
kubectl create configmap page -n feedback --from-literal=index.html='Tell us what you think'
kubectl run client -n feedback --image=busybox:1.36 --restart=Never -- sleep 86400
cat > /tmp/exam/lint/feedback.yaml <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: feedback
  namespace: feedback
spec:
  replicas: 1
  selector:
    matchLabels:
      app: feedback
  template:
    metadata:
      labels:
        app: feedback
    spec:
      containers:
        - name: web
          image: busybox:latest
          command: ["httpd", "-f", "-p", "8080", "-h", "/www"]
          ports:
            - containerPort: 8080
          securityContext:
            privileged: true
          volumeMounts:
            - name: page
              mountPath: /www
      volumes:
        - name: page
          configMap:
            name: page
---
apiVersion: v1
kind: Service
metadata:
  name: feedback
  namespace: feedback
spec:
  selector:
    app: feedbacks
  ports:
    - port: 80
      targetPort: 8080
EOF
