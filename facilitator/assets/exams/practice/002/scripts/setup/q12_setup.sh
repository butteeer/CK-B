#!/bin/bash
# Question 12: Rescue the data of a deleted claim

kubectl create namespace billing
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: PersistentVolume
metadata:
  name: billing-data
spec:
  capacity: {storage: 1Gi}
  accessModes: [ReadWriteOnce]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath: {path: /tmp/billing-data}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: billing-old
  namespace: billing
spec:
  accessModes: [ReadWriteOnce]
  storageClassName: manual
  volumeName: billing-data
  resources: {requests: {storage: 1Gi}}
EOF
kubectl wait pvc billing-old -n billing --for=jsonpath='{.status.phase}'=Bound --timeout=60s
kubectl delete pvc billing-old -n billing
kubectl wait pv billing-data --for=jsonpath='{.status.phase}'=Released --timeout=60s
mkdir -p /tmp/exam && kubectl get pv billing-data -o jsonpath='{.metadata.uid}' > /tmp/exam/.billing-volume
