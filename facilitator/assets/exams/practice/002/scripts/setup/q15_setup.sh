#!/bin/bash
# Question 15: Bind a claim to an existing volume

kubectl create namespace archive
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata: {name: archive-disk}
spec:
  capacity: {storage: 2Gi}
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  persistentVolumeReclaimPolicy: Retain
  hostPath: {path: /srv/archive-disk, type: DirectoryOrCreate}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: records, namespace: archive}
spec:
  accessModes: [ReadWriteMany]
  storageClassName: manual
  resources: {requests: {storage: 5Gi}}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: records, namespace: archive}
spec:
  replicas: 1
  selector: {matchLabels: {app: records}}
  template:
    metadata: {labels: {app: records}}
    spec:
      containers:
        - name: records
          image: nginx:1.27-alpine
          volumeMounts: [{name: data, mountPath: /usr/share/nginx/html}]
      volumes: [{name: data, persistentVolumeClaim: {claimName: records}}]
EOF
