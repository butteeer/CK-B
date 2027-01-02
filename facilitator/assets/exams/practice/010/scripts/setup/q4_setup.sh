#!/bin/bash
# Question 4: Repair a kubelet that stops right after its start

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF'
echo 'KUBELET_KUBEADM_ARGS="--container-runtime=remote"' > /var/lib/kubelet/kubeadm-flags.env
sed -i '/^clusterDNS:$/{n;d}' /var/lib/kubelet/config.yaml
sed -i 's/^clusterDNS:$/clusterDNS: 10.96.0.10/' /var/lib/kubelet/config.yaml
systemctl restart kubelet
EOF
broken worker1
