#!/bin/bash
# Question 43: Give a container only the secret it needs

kubectl create namespace mailing
kubectl create secret generic smtp -n mailing --from-literal=password=$(openssl rand -hex 8) --from-literal=admin-password=$(openssl rand -hex 8) --from-literal=api-token=$(openssl rand -hex 16)
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: sender, namespace: mailing}
spec:
  replicas: 1
  selector: {matchLabels: {app: sender}}
  template:
    metadata: {labels: {app: sender}}
    spec:
      terminationGracePeriodSeconds: 1
      securityContext: {runAsUser: 10001, runAsGroup: 10001, fsGroup: 10001}
      containers:
        - name: sender
          image: busybox:1.36
          command: [sh, -c, 'while true; do [ -r /etc/smtp/password ] && echo "password found" || echo "password missing"; sleep 5; done']
          envFrom: [{prefix: SMTP_, secretRef: {name: smtp}}]
          volumeMounts: [{name: smtp, mountPath: /etc/smtp, readOnly: true}]
      volumes: [{name: smtp, secret: {secretName: smtp}}]
EOF
kubectl wait pods --all -n mailing --for=condition=Ready --timeout=90s
