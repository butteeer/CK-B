#!/bin/bash
# Question 8: Update an old configuration file of kubeadm

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
cd /home/candidate || exit 1
rm -f kubeadm-new.yaml
cat > kubeadm-old.yaml <<'YAML'
apiVersion: kubeadm.k8s.io/v1beta3
kind: ClusterConfiguration
clusterName: harbor
kubernetesVersion: v1.36.8
networking:
  podSubnet: 10.50.0.0/16
  serviceSubnet: 10.96.0.0/12
apiServer:
  certSANs:
  - harbor.example.com
  - 192.168.40.10
  extraArgs:
    event-ttl: 3h
    profiling: "false"
controllerManager:
  extraArgs:
    terminated-pod-gc-threshold: "200"
YAML
chown candidate: kubeadm-old.yaml
EOF
