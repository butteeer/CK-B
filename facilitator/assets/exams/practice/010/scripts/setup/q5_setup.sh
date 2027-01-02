#!/bin/bash
# Question 5: Repair a container runtime that refuses the kubelet

. "$(dirname "$0")/../vm.sh"
on worker2 <<'EOF'
config=/etc/containerd/config.toml
sed -i '/^ *disabled_plugins *=/d' $config
sed -i '0,/^version *=.*/s//&\ndisabled_plugins = ["io.containerd.grpc.v1.cri"]/' $config
grep -q '^disabled_plugins' $config || exit 1
systemctl restart containerd
systemctl restart kubelet
EOF
broken worker2
