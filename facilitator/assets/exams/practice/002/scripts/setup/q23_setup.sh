#!/bin/bash
# Question 23: Close a gap in a NetworkPolicy

kubectl create namespace payroll
kubectl create namespace finance
kubectl label namespace finance team=finance
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: db, namespace: payroll, labels: {app: db}}
spec:
  containers:
    - name: db
      image: busybox:1.36
      command: [sh, -c, 'mkdir /www; echo salaries > /www/index.html; exec httpd -f -p 5432 -h /www']
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: db, namespace: payroll}
spec:
  podSelector: {matchLabels: {app: db}}
  policyTypes: [Ingress]
  ingress:
    - from:
        - namespaceSelector: {matchLabels: {team: finance}}
        - podSelector: {matchLabels: {app: report}}
EOF
kubectl expose pod db -n payroll --port=5432
kubectl run job -n payroll --image=busybox:1.36 --restart=Never --labels=app=report -- sleep 86400
kubectl run report -n finance --image=busybox:1.36 --restart=Never --labels=app=report -- sleep 86400
kubectl run wiki -n finance --image=busybox:1.36 --restart=Never --labels=app=wiki -- sleep 86400
kubectl wait pods --all -n payroll --for=condition=Ready --timeout=90s
kubectl wait pods --all -n finance --for=condition=Ready --timeout=90s
