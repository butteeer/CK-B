#!/bin/bash
# Question 42: Clean up before you enforce a standard

kubectl create namespace legacy
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata: {name: billing, namespace: legacy}
spec:
  selector: {matchLabels: {app: billing}}
  template:
    metadata: {labels: {app: billing}}
    spec: {containers: [{name: main, image: 'busybox:1.36', command: [sleep, '86400'], securityContext: {runAsUser: 0}}]}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: exporter, namespace: legacy}
spec:
  selector: {matchLabels: {app: exporter}}
  template:
    metadata: {labels: {app: exporter}}
    spec:
      containers: [{name: main, image: 'busybox:1.36', command: [sleep, '86400'], volumeMounts: [{name: logs, mountPath: /logs, readOnly: true}]}]
      volumes: [{name: logs, hostPath: {path: /var/log}}]
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: proxy, namespace: legacy}
spec:
  selector: {matchLabels: {app: proxy}}
  template:
    metadata: {labels: {app: proxy}}
    spec: {containers: [{name: main, image: 'nginx:1.27-alpine', securityContext: {capabilities: {add: [NET_BIND_SERVICE]}}}]}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: tuner, namespace: legacy}
spec:
  selector: {matchLabels: {app: tuner}}
  template:
    metadata: {labels: {app: tuner}}
    spec: {containers: [{name: main, image: 'busybox:1.36', command: [sleep, '86400'], securityContext: {runAsUser: 10001, capabilities: {add: [SYS_NICE]}}}]}
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: wiki, namespace: legacy}
spec:
  selector: {matchLabels: {app: wiki}}
  template:
    metadata: {labels: {app: wiki}}
    spec: {containers: [{name: main, image: 'nginx:1.27-alpine', securityContext: {allowPrivilegeEscalation: true}}]}
EOF
kubectl wait pods --all -n legacy --for=condition=Ready --timeout=90s
