#!/bin/bash
# Setup for Question 5: Binary Verification

# Create namespace if it doesn't exist
kubectl create namespace binary-verify 2>/dev/null || true

# The nodes run k3s. It has kubectl and the kubelet in one program, and no /usr/bin.
# So put this program at the two places where the student looks for them.
nodes=$(kubectl get nodes -o jsonpath='{.items[*].metadata.name}')
for node in $nodes; do
  kubectl apply -f - <<EOF
apiVersion: v1
kind: Pod
metadata:
  name: link-binaries-$node
  namespace: binary-verify
  labels:
    app: link-binaries
spec:
  nodeName: $node
  restartPolicy: Never
  containers:
  - name: link
    image: busybox
    command: ["sh", "-c", "mkdir -p /node/usr/bin && ln -f /node/bin/k3s /node/usr/bin/kubectl && ln -f /node/bin/k3s /node/usr/bin/kubelet"]
    volumeMounts:
    - name: node
      mountPath: /node
  volumes:
  - name: node
    hostPath:
      path: /
EOF
done
kubectl wait pod -l app=link-binaries -n binary-verify --for=jsonpath='{.status.phase}'=Succeeded --timeout=120s
kubectl delete pod -l app=link-binaries -n binary-verify --force --grace-period=0 2>/dev/null

echo "Setup completed for Question 5"
exit 0 