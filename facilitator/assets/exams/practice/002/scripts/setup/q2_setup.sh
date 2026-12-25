#!/bin/bash
# Question 2: Get a Pod past its init container

kubectl create namespace startup
kubectl create configmap ledger-config -n startup --from-literal=MODE=draft
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
  namespace: startup
spec:
  selector:
    matchLabels: {app: ledger}
  template:
    metadata:
      labels: {app: ledger}
    spec:
      initContainers:
        - name: check-config
          image: busybox:1.36
          envFrom:
            - configMapRef: {name: ledger-config}
          command:
            - sh
            - -c
            - |
              if [ "$MODE" != "live" ]; then
                echo "MODE is '$MODE' but must be 'live'" >&2
                exit 1
              fi
      containers:
        - name: app
          image: busybox:1.36
          command: ["sleep", "86400"]
EOF
