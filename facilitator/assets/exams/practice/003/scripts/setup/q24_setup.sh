#!/bin/bash
# Question 24: Use your own seccomp profile

kubectl create namespace converter
kubectl create namespace node-files
kubectl apply -f - <<'EOF'
apiVersion: apps/v1
kind: DaemonSet
metadata: {name: seccomp-profiles, namespace: node-files}
spec:
  selector: {matchLabels: {app: seccomp-profiles}}
  template:
    metadata: {labels: {app: seccomp-profiles}}
    spec:
      tolerations: [{operator: Exists}]
      containers:
        - name: copy
          image: busybox:1.36
          command:
            - sh
            - -c
            - |
              mkdir -p /seccomp/profiles
              echo '{"defaultAction": "SCMP_ACT_ALLOW", "syscalls": [{"names": ["mkdir", "mkdirat"], "action": "SCMP_ACT_ERRNO"}]}' > /seccomp/profiles/converter.json
              touch /tmp/done; exec sleep 86400
          readinessProbe: {exec: {command: [test, -e, /tmp/done]}, periodSeconds: 1}
          volumeMounts: [{name: seccomp, mountPath: /seccomp}]
      volumes: [{name: seccomp, hostPath: {path: /var/lib/kubelet/seccomp, type: DirectoryOrCreate}}]
---
apiVersion: apps/v1
kind: Deployment
metadata: {name: converter, namespace: converter}
spec:
  replicas: 1
  selector: {matchLabels: {app: converter}}
  template:
    metadata: {labels: {app: converter}}
    spec:
      terminationGracePeriodSeconds: 1
      containers:
        - name: converter
          image: busybox:1.36
          command: [sh, -c, 'while true; do if mkdir /tmp/probe 2> /dev/null; then echo "creating folders is possible"; rmdir /tmp/probe; else echo "creating folders is blocked"; fi; sleep 4; done']
EOF
kubectl rollout status daemonset seccomp-profiles -n node-files --timeout=60s
kubectl rollout status deployment converter -n converter --timeout=60s
