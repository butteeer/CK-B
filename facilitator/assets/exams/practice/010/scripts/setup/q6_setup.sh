#!/bin/bash
# Question 6: Let a node start a Pod by itself

. "$(dirname "$0")/../vm.sh"
k create configmap beacon-settings -n default --from-literal=MODE=quiet --from-literal=INTERVAL=30
on worker1 <<'EOF'
sed -i 's#^staticPodPath:.*#staticPodPath: /etc/kubelet.d#' /var/lib/kubelet/config.yaml
grep -q '^staticPodPath: /etc/kubelet.d$' /var/lib/kubelet/config.yaml || exit 1
mkdir -p /etc/kubelet.d
cat > /etc/kubelet.d/beacon.yaml <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: beacon
  namespace: default
spec:
  containers:
  - name: beacon
    image: busybox:1.36
    command: ["sh", "-c", "while true; do echo \"beacon: $MODE\"; sleep \"$INTERVAL\"; done"]
    envFrom:
    - configMapRef:
        name: beacon-settings
YAML
systemctl restart kubelet
EOF
running() { on worker1 <<< '[ "$(curl -s -m 5 http://127.0.0.1:10248/healthz)" = ok ]'; }
within 60 running || { echo "ERROR: the kubelet of worker1 does not run"; exit 1; }
