#!/bin/bash
# Question 30: Remove a namespace that will not go away

kubectl create namespace old-project
kubectl create namespace vault
kubectl apply -f - <<'EOF'
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata: {name: backupplans.vault.example}
spec:
  group: vault.example
  scope: Namespaced
  names: {plural: backupplans, singular: backupplan, kind: BackupPlan}
  versions:
    - name: v1
      served: true
      storage: true
      schema: {openAPIV3Schema: {type: object, properties: {spec: {type: object, properties: {every: {type: string}}}}}}
EOF
kubectl wait crd backupplans.vault.example --for=condition=Established --timeout=30s
kubectl apply -f - <<'EOF'
apiVersion: vault.example/v1
kind: BackupPlan
metadata: {name: nightly, namespace: old-project, finalizers: [vault.example/remove-copies]}
spec: {every: 1d}
---
apiVersion: vault.example/v1
kind: BackupPlan
metadata: {name: weekly, namespace: vault, finalizers: [vault.example/remove-copies]}
spec: {every: 7d}
EOF
kubectl create configmap notes -n old-project --from-literal=owner=nobody
kubectl delete namespace old-project --wait=false
sleep 3
