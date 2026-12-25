#!/bin/bash
# Question 25: Prepare an AppArmor profile for a Pod

mkdir -p /tmp/exam/apparmor
kubectl create namespace scans
cat > /tmp/exam/apparmor/scanner-readonly <<'EOF'
#include <tunables/global>

profile change-me flags=(attach_disconnected) {
  #include <abstractions/base>

  # All files may be used
  file,
}
EOF
cat > /tmp/exam/apparmor/pod.yaml <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: scan
  namespace: scans
spec:
  containers:
    - name: scanner
      image: busybox:1.36
      command: ["sleep", "86400"]
    - name: report
      image: nginx:1.27-alpine
EOF
