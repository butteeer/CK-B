#!/bin/bash
# Question 14: Keep a volume when its claim is deleted

kubectl create namespace accounts
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: books, namespace: accounts}
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: local-path
  resources: {requests: {storage: 1Gi}}
---
apiVersion: v1
kind: Pod
metadata: {name: bookkeeper, namespace: accounts}
spec:
  containers:
    - name: bookkeeper
      image: busybox:1.36
      command: [sh, -c, 'echo "balance 100" >> /books/ledger.txt; sleep 86400']
      volumeMounts: [{name: books, mountPath: /books}]
  volumes: [{name: books, persistentVolumeClaim: {claimName: books}}]
EOF
kubectl wait pods --all -n accounts --for=condition=Ready --timeout=90s
