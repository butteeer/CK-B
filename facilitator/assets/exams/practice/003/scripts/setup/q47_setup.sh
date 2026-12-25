#!/bin/bash
# Question 47: Find containers without a syscall filter

kubectl create namespace workshop
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: lathe, namespace: workshop}
spec:
  replicas: 1
  selector: {matchLabels: {app: lathe}}
  template:
    metadata: {labels: {app: lathe}}
    spec:
      terminationGracePeriodSeconds: 1
      securityContext: {seccompProfile: {type: RuntimeDefault}}
      containers:
        - {name: lathe, image: 'busybox:1.36', command: [sleep, '86400']}
        - {name: gauge, image: 'busybox:1.36', command: [sleep, '86400'], securityContext: {seccompProfile: {type: Unconfined}}}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: drill, namespace: workshop}
spec:
  replicas: 1
  selector: {matchLabels: {app: drill}}
  template:
    metadata: {labels: {app: drill}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - {name: drill, image: 'busybox:1.36', command: [sleep, '86400'], securityContext: {seccompProfile: {type: RuntimeDefault}}}
        - {name: cooler, image: 'busybox:1.36', command: [sleep, '86400']}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: press, namespace: workshop}
spec:
  replicas: 1
  selector: {matchLabels: {app: press}}
  template:
    metadata: {labels: {app: press}}
    spec:
      terminationGracePeriodSeconds: 1
      securityContext: {seccompProfile: {type: Unconfined}}
      containers:
        - {name: press, image: 'busybox:1.36', command: [sleep, '86400']}
EOF
for name in lathe drill press; do kubectl rollout status deployment $name -n workshop --timeout=60s; done
