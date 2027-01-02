#!/bin/bash
# Question 16: Find out why no Pod gets a node

. "$(dirname "$0")/../vm.sh"
k create namespace farm
# A certificate for the scheduler that has run out
on cp1 <<'EOF' || { echo "ERROR: the certificate could not be made"; exit 1; }
work=$(mktemp -d) && cd "$work" && : > index.txt && openssl rand -hex 8 > serial || exit 1
trap 'rm -rf "$work"' EXIT
cat > ca.cnf <<'CONF'
[ca]
default_ca = d
[d]
database = index.txt
new_certs_dir = .
serial = serial
default_md = sha256
policy = p
x509_extensions = e
[p]
commonName = supplied
[e]
keyUsage = critical,digitalSignature,keyEncipherment
extendedKeyUsage = clientAuth
CONF
pki=/etc/kubernetes/pki
openssl req -new -newkey rsa:2048 -nodes -keyout s.key -out s.csr -subj /CN=system:kube-scheduler 2> /dev/null
openssl ca -batch -notext -config ca.cnf -cert $pki/ca.crt -keyfile $pki/ca.key \
  -startdate "$(date -u -d '366 days ago' +%Y%m%d%H%M%SZ)" -enddate "$(date -u -d yesterday +%Y%m%d%H%M%SZ)" -in s.csr -out s.crt 2> /dev/null || exit 1
kubectl config --kubeconfig /etc/kubernetes/scheduler.conf set-credentials system:kube-scheduler \
  --client-certificate s.crt --client-key s.key --embed-certs > /dev/null || exit 1
pkill -x kube-scheduler
EOF
# The new process has to be refused before the Pods are created
refused() { ! on cp1 <<< 'kubectl --kubeconfig /etc/kubernetes/scheduler.conf --request-timeout=10s get nodes > /dev/null 2>&1'; }
within 20 refused && sleep 5
k apply -f - <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: harvest
  namespace: farm
spec:
  replicas: 2
  selector:
    matchLabels:
      app: harvest
  template:
    metadata:
      labels:
        app: harvest
    spec:
      terminationGracePeriodSeconds: 1
      containers:
      - name: harvest
        image: busybox:1.36
        command: ["sh", "-c", "while true; do sleep 10; done"]
EOF
sleep 10
[ "$(k get pods -n farm -o jsonpath='{.items[*].status.phase}')" = 'Pending Pending' ] && [ -z "$(k get pods -n farm -o jsonpath='{.items[*].spec.nodeName}' | tr -d ' ')" ] \
  || { echo "ERROR: the scheduler still works"; exit 1; }
