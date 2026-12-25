#!/bin/bash
# Question 48: Let several groups in with one rule

kubectl create namespace billing
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: ledger, namespace: billing, labels: {app: ledger}}
spec:
  terminationGracePeriodSeconds: 1
  containers:
    - name: ledger
      image: busybox:1.36
      command: [sh, -c, 'echo invoices > /tmp/index.html; httpd -p 9090 -h /tmp; exec httpd -f -p 8080 -h /tmp']
      readinessProbe: {tcpSocket: {port: 8080}, periodSeconds: 1}
---
apiVersion: v1
kind: Service
metadata: {name: ledger, namespace: billing}
spec:
  selector: {app: ledger}
  ports: [{name: http, port: 8080}, {name: admin, port: 9090}]
---
apiVersion: v1
kind: Pod
metadata: {name: api, namespace: billing, labels: {role: api}}
spec:
  terminationGracePeriodSeconds: 1
  containers: [{name: app, image: 'busybox:1.36', command: [sleep, '86400']}]
---
apiVersion: v1
kind: Pod
metadata: {name: worker, namespace: billing, labels: {role: worker}}
spec:
  terminationGracePeriodSeconds: 1
  containers: [{name: app, image: 'busybox:1.36', command: [sleep, '86400']}]
---
apiVersion: v1
kind: Pod
metadata: {name: website, namespace: billing, labels: {role: website}}
spec:
  terminationGracePeriodSeconds: 1
  containers: [{name: app, image: 'busybox:1.36', command: [sleep, '86400']}]
---
apiVersion: v1
kind: Pod
metadata: {name: old-worker, namespace: billing, labels: {role: worker, suspended: since-may}}
spec:
  terminationGracePeriodSeconds: 1
  containers: [{name: app, image: 'busybox:1.36', command: [sleep, '86400']}]
EOF
kubectl wait pod --all -n billing --for=condition=Ready --timeout=60s
