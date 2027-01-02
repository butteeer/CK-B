#!/bin/bash
# Question 15: Take a machine from an old cluster into this one

. "$(dirname "$0")/../vm.sh"
# worker2 leaves this cluster, and gets the files that a node of another cluster would have
on worker2 <<'EOF' || { echo "ERROR: worker2 could not be prepared"; exit 1; }
systemctl stop kubelet
crictl pods -q | xargs -r crictl rmp -f > /dev/null 2>&1
cd /etc/kubernetes || exit 1
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout /dev/null -out pki/ca.crt -subj /CN=kubernetes 2> /dev/null
sed -i -E 's#^( *server: ).*#\1https://172.20.0.5:6443#' kubelet.conf
rm -rf /etc/cni/net.d/*
cat > /etc/cni/net.d/05-depot.conflist <<'JSON'
{
  "cniVersion": "1.0.0",
  "name": "depot",
  "plugins": [
    {
      "type": "bridge",
      "bridge": "depot0",
      "isGateway": true,
      "ipMasq": true,
      "ipam": {"type": "host-local", "ranges": [[{"subnet": "10.99.0.0/16"}]], "routes": [{"dst": "0.0.0.0/0"}]}
    }
  ]
}
JSON
systemctl restart containerd
systemctl start kubelet
EOF
k delete node worker2 --ignore-not-found
k delete secrets -n kube-system --field-selector type=bootstrap.kubernetes.io/token
# Nothing may bring the node back
sleep 5
! k get node worker2 > /dev/null 2>&1 && k get --raw /readyz > /dev/null
