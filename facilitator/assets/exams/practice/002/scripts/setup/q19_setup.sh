#!/bin/bash
# Question 19: Give a server outside the cluster a Service name

kubectl create namespace orders
kubectl create namespace outside
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: legacy-db, namespace: outside}
spec:
  hostNetwork: true
  nodeName: k3d-cluster-agent-0
  containers:
    - name: db
      image: busybox:1.36
      command: [sh, -c, 'mkdir /www; echo "legacy database ok" > /www/index.html; exec httpd -f -p 8900 -h /www']
EOF
kubectl run client -n orders --image=busybox:1.36 --restart=Never -- sleep 86400
kubectl wait pods --all -n orders --for=condition=Ready --timeout=90s
kubectl wait pods --all -n outside --for=condition=Ready --timeout=90s
mkdir -p /tmp/exam/database
kubectl get pod legacy-db -n outside -o jsonpath='{.status.hostIP}' > /tmp/exam/database/address.txt
