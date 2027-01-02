#!/bin/bash
# Turns Ubuntu into a node without a cluster. Runs once, as root in a virtual machine.
# Usage: node.sh <Kubernetes version> <image>...
set -eo pipefail
export DEBIAN_FRONTEND=noninteractive
version=$1
shift

# Nothing may update itself while somebody solves a question
systemctl disable --now snapd.service snapd.socket snapd.seeded.service unattended-upgrades \
  apt-daily.timer apt-daily-upgrade.timer motd-news.timer 2> /dev/null || true

apt-get update -qq
apt-get install -y -qq --no-install-recommends containerd curl wget gpg ca-certificates iptables conntrack socat \
  apparmor apparmor-utils bash-completion jq openssl python3-yaml vim-tiny nano less man-db iproute2 iputils-ping procps > /dev/null

# candidate has no password and logs in without one, like on the terminal machine. Only the network of CK-B gets here.
printf 'PasswordAuthentication yes\nPermitEmptyPasswords yes\n' > /etc/ssh/sshd_config.d/10-candidate.conf

printf 'overlay\nbr_netfilter\n' > /etc/modules-load.d/kubernetes.conf
printf 'net.ipv4.ip_forward=1\nnet.bridge.bridge-nf-call-iptables=1\n' > /etc/sysctl.d/kubernetes.conf
modprobe overlay
modprobe br_netfilter
sysctl -q --system

mkdir -p /etc/containerd /etc/apt/keyrings
containerd config default | sed 's/SystemdCgroup = false/SystemdCgroup = true/' > /etc/containerd/config.toml
systemctl restart containerd

minor=${version%.*}
curl -fsSL "https://pkgs.k8s.io/core:/stable:/v$minor/deb/Release.key" | gpg --dearmor -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/v$minor/deb/ /" > /etc/apt/sources.list.d/kubernetes.list
apt-get update -qq
apt-get install -y -qq "kubelet=$version-*" "kubeadm=$version-*" "kubectl=$version-*" cri-tools > /dev/null
apt-mark hold kubelet kubeadm kubectl > /dev/null
crictl config runtime-endpoint unix:///run/containerd/containerd.sock

{ kubeadm config images list --kubernetes-version "v$version"; printf '%s\n' "$@"; } | xargs -P4 -I{} crictl pull {} > /dev/null

# Like on the machines of the exam
cat > /etc/profile.d/kubernetes.sh <<'X'
if [ -n "$BASH_VERSION" ] && [ -r /usr/share/bash-completion/bash_completion ]; then
  . /usr/share/bash-completion/bash_completion
  . <(kubectl completion bash)
  alias k=kubectl
  complete -o default -F __start_kubectl k
fi
X
# "sudo -i" and "ssh" both start a login shell, other shells read this file
echo '[ -z "$PS1" ] || . /etc/profile.d/kubernetes.sh' >> /etc/bash.bashrc
apt-get clean
