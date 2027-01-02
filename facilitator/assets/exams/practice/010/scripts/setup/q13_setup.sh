#!/bin/bash
# Question 13: Find out why Pods on one node never start

. "$(dirname "$0")/../vm.sh"
on worker2 <<'EOF'
cat > /etc/cni/net.d/00-legacy.conflist <<'JSON'
{
  "cniVersion": "1.0.0",
  "name": "legacy",
  "plugins": [
    {
      "type": "legacy-bridge",
      "bridge": "legacy0",
      "isGateway": true,
      "ipam": {"type": "host-local", "subnet": "10.99.0.0/16"}
    }
  ]
}
JSON
systemctl restart containerd
EOF
k create namespace parcels
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: courier
  namespace: parcels
spec:
  replicas: 2
  selector:
    matchLabels:
      app: courier
  template:
    metadata:
      labels:
        app: courier
    spec:
      nodeSelector:
        kubernetes.io/hostname: worker2
      terminationGracePeriodSeconds: 1
      containers:
      - name: courier
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
failed() { k get events -n parcels | grep -q FailedCreatePodSandBox; }
within 90 failed || { echo "ERROR: new Pods start on worker2"; exit 1; }
