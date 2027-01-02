#!/bin/bash
# Makes a cluster with kubeadm. Runs once, as root on the control plane. Its last line is the
# command that adds the other nodes.
# Usage: control-plane.sh <Kubernetes version> <own address> <name of the control plane>
set -eo pipefail

# The name allows a second control plane later. kubeadm cannot add one to a cluster without it.
cat > /root/kubeadm.yaml <<X
apiVersion: kubeadm.k8s.io/v1beta4
kind: InitConfiguration
localAPIEndpoint: {advertiseAddress: $2}
---
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
kubernetesVersion: v$1
controlPlaneEndpoint: $3:6443
networking: {podSubnet: 10.244.0.0/16}
X
kubeadm init --config /root/kubeadm.yaml
rm /root/kubeadm.yaml

mkdir -p /root/.kube /home/candidate/.kube
cp /etc/kubernetes/admin.conf /root/.kube/config
cp /etc/kubernetes/admin.conf /home/candidate/.kube/config
chown -R candidate: /home/candidate/.kube

# In the version of this cluster. Ubuntu only has old ones.
cp "/proc/$(pgrep -xo etcd)/root/usr/local/bin/"{etcdctl,etcdutl} /usr/local/bin/

kubeadm token create --print-join-command
