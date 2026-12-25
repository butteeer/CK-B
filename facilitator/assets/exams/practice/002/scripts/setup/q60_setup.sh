#!/bin/bash
# Question 60: Repair the manifest of the scheduler

mkdir -p /tmp/exam/scheduler
cd /tmp/exam/scheduler || exit 1
cat > kube-scheduler.yaml <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: kube-scheduler
  namespace: kube-system
  labels:
    component: kube-scheduler
    tier: control-plane
spec:
  hostNetwork: true
  priorityClassName: system-node-critical
  containers:
    - name: kube-scheduler
      image: registry.k8s.io/kube-scheduler:v1.31.5
      command:
        - kube-scheduler
        - --authentication-kubeconfig=/etc/kubernetes/scheduler.conf
        - --authorization-kubeconfig=/etc/kubernetes/scheduler.conf
        - --bind-address=127.0.0.1
        - --kubeconfig=/etc/kubernetes/scheduler.conf
        - --leader-elect=yes
      livenessProbe:
        httpGet:
          host: 127.0.0.1
          path: /healthz
          port: 10251
          scheme: HTTPS
        initialDelaySeconds: 10
        periodSeconds: 10
        failureThreshold: 8
      volumeMounts:
        - name: kubeconfig
          mountPath: /etc/kubernetes/schedule.conf
          readOnly: true
  volumes:
    - name: kubeconfig
      hostPath:
        path: /etc/kubernetes/scheduler.conf
        type: FileOrCreate
EOF
cat > attempts.log <<'EOF'
=== first attempt, container log
Error: invalid argument "yes" for "--leader-elect" flag: strconv.ParseBool: parsing "yes": invalid syntax

=== second attempt, leader election corrected for a test, container log
E run.go: "command failed" err="stat /etc/kubernetes/scheduler.conf: no such file or directory"

=== third attempt, kubeconfig corrected for a test, container log
I secure_serving.go: Serving securely on 127.0.0.1:10259
I leaderelection.go: attempting to acquire leader lease kube-system/kube-scheduler...

=== third attempt, kubelet events
Warning  Unhealthy  Liveness probe failed: Get "https://127.0.0.1:10251/healthz": dial tcp 127.0.0.1:10251: connect: connection refused
Normal   Killing    Container kube-scheduler failed liveness probe, will be restarted
EOF
