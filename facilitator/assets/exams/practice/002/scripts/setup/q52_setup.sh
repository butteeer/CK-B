#!/bin/bash
# Question 52: Give a slow application time to start

kubectl create namespace slowstart
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: importer, namespace: slowstart}
spec:
  replicas: 1
  selector: {matchLabels: {app: importer}}
  template:
    metadata: {labels: {app: importer}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: importer
          image: busybox:1.36
          command: [sh, -c, 'mkdir /www; echo ok > /www/health; echo "loading data"; sleep 20; echo "ready"; exec httpd -f -p 8080 -h /www']
          ports: [{containerPort: 8080}]
          livenessProbe: {httpGet: {path: /health, port: 8080}, periodSeconds: 5, failureThreshold: 2}
          readinessProbe: {httpGet: {path: /health, port: 8080}, periodSeconds: 5}
EOF
