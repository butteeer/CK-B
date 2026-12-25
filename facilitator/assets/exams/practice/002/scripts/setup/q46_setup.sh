#!/bin/bash
# Question 46: Look into a container without a shell

mkdir -p /tmp/exam/debug
kubectl create namespace minimal
code=$(openssl rand -hex 6)
sha256sum <<< "$code" > /tmp/exam/.session-code
kubectl create secret generic session -n minimal --from-literal=code="$code"
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata: {name: clock, namespace: minimal}
spec:
  initContainers:
    - name: prepare
      image: busybox:1.36
      command: [sh, -c, 'echo "$CODE" > /state/session.txt']
      env: [{name: CODE, valueFrom: {secretKeyRef: {name: session, key: code}}}]
      volumeMounts: [{name: state, mountPath: /state}]
  containers:
    - name: clock
      image: registry.k8s.io/pause:3.9
      securityContext: {runAsUser: 0}
      volumeMounts: [{name: state, mountPath: /state}]
  volumes: [{name: state, emptyDir: {medium: Memory}}]
EOF
kubectl wait pod clock -n minimal --for=condition=Ready --timeout=60s
kubectl delete secret session -n minimal
kubectl get pod clock -n minimal -o jsonpath='{.metadata.uid}' > /tmp/exam/.clock-uid
