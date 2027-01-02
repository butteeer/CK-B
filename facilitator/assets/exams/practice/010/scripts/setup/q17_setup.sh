#!/bin/bash
# Question 17: Find out why nothing happens after a Deployment

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF' || { echo "ERROR: the manifest could not be changed"; exit 1; }
file=/etc/kubernetes/manifests/kube-controller-manager.yaml
sed -i 's#--kubeconfig=/etc/kubernetes/controller-manager.conf#--kubeconfig=/etc/kubernetes/controller.conf#' $file
grep -q -- '- --kubeconfig=/etc/kubernetes/controller.conf$' $file
EOF
stopped() { on cp1 <<< 'sleep 1; ! curl -sk -m 3 -o /dev/null https://127.0.0.1:10257/healthz'; }
within 60 stopped || { echo "ERROR: the controller manager still runs"; exit 1; }
k create namespace harbour
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: crane
  namespace: harbour
spec:
  replicas: 1
  selector:
    matchLabels:
      app: crane
  template:
    metadata:
      labels:
        app: crane
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: crane
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
sleep 8
[ -z "$(k get replicasets -n harbour -o name)" ] || { echo "ERROR: the Deployment still gets Pods"; exit 1; }
mkdir -p /tmp/exam && k get deployment crane -n harbour -o jsonpath='{.metadata.uid}' > /tmp/exam/.crane
