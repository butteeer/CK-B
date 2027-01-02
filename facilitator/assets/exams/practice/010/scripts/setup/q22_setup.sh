#!/bin/bash
# Question 22: Give a Pod its own kernel

. "$(dirname "$0")/../vm.sh"
archive=$(download https://storage.googleapis.com/gvisor/releases/release/20261214.0/x86_64/gvisor.tar.bz2 \
  b5bd0807826324586e85176de56cecbcd19ef8504fa406f063336c91921c191e) || { echo "ERROR: gVisor could not be downloaded"; exit 1; }
# This machine has no program for bz2
python3 -c 'import bz2, shutil, sys; shutil.copyfileobj(bz2.open(sys.argv[1]), sys.stdout.buffer)' "$archive" | timeout 120 ssh -q -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null candidate@worker2 \
  'sudo tar -xf - -C /usr/local/bin && /usr/local/bin/runsc --version > /dev/null' || { echo "ERROR: gVisor could not be installed"; exit 1; }
k create namespace sandbox
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: untrusted
  namespace: sandbox
spec:
  selector:
    matchLabels:
      app: untrusted
  template:
    metadata:
      labels:
        app: untrusted
    spec:
      nodeSelector:
        kubernetes.io/hostname: worker2
      terminationGracePeriodSeconds: 1
      containers:
      - name: untrusted
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
timeout 60 kubectl rollout status deployment untrusted -n sandbox --timeout=50s
