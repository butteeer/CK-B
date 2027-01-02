#!/bin/bash
# Takes a node back to an older version of Kubernetes, to practice upgrades. Runs once, as root in
# a virtual machine. The images of the newer version stay, so the upgrade itself is quick.
# Usage: older-node.sh <Kubernetes version>
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive
version=$1

sed -i "s|/v[0-9.]*/deb|/v${version%.*}/deb|" /etc/apt/sources.list.d/kubernetes.list
apt-get update -qq
apt-mark unhold kubelet kubeadm kubectl > /dev/null
apt-get install -y -qq --allow-downgrades "kubelet=$version-*" "kubeadm=$version-*" "kubectl=$version-*" > /dev/null
apt-mark hold kubelet kubeadm kubectl > /dev/null
kubeadm config images list --kubernetes-version "v$version" | xargs -P4 -I{} crictl pull {} > /dev/null
apt-get clean
