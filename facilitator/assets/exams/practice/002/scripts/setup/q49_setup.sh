#!/bin/bash
# Question 49: Let an application read its settings

kubectl create namespace flags
kubectl create serviceaccount flags -n flags
kubectl create configmap flags-settings -n flags --from-literal=new-search=on
kubectl create configmap other-settings -n flags --from-literal=password-hint=none
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata: {name: flags-reader, namespace: flags}
rules: [{apiGroups: [''], resources: [configmap], resourceNames: [flags-settings], verbs: [get]}]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata: {name: flags-reader, namespace: flags}
roleRef: {apiGroup: rbac.authorization.k8s.io, kind: Role, name: flags-reader}
subjects: [{kind: ServiceAccount, name: flags, namespace: default}]
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: flags, namespace: flags}
spec:
  replicas: 1
  selector: {matchLabels: {app: flags}}
  template:
    metadata: {labels: {app: flags}}
    spec:
      serviceAccountName: flags
      containers:
        - name: flags
          image: curlimages/curl:8.11.1
          command:
            - sh
            - -c
            - |
              account=/var/run/secrets/kubernetes.io/serviceaccount
              until curl -sf --cacert $account/ca.crt -H "Authorization: Bearer $(cat $account/token)" https://kubernetes.default.svc/api/v1/namespaces/flags/configmaps/flags-settings -o /tmp/settings; do
                echo "ERROR cannot read the ConfigMap flags-settings: access denied"; sleep 3
              done
              echo "settings loaded"; exec sleep 86400
          readinessProbe: {exec: {command: [test, -e, /tmp/settings]}, periodSeconds: 2}
EOF
sleep 2
