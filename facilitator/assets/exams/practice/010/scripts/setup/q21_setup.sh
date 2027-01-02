#!/bin/bash
# Question 21: Find the program that was changed

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF' || { echo "ERROR: the program could not be changed"; exit 1; }
cd /home/candidate && rm -f changed.txt
[ -s checksums.txt ] || sha256sum /usr/bin/{kubeadm,kubectl,crictl,containerd} /usr/bin/kubelet /usr/sbin/runc > checksums.txt
chown candidate: checksums.txt
# A few bytes at the end change the checksum, but not what the program does
sha256sum --quiet -c checksums.txt > /dev/null 2>&1 || exit 0
cp -p /usr/bin/kubelet /usr/bin/.kubelet && printf 'changed' >> /usr/bin/.kubelet && mv /usr/bin/.kubelet /usr/bin/kubelet || exit 1
systemctl restart kubelet
! sha256sum --quiet -c checksums.txt > /dev/null 2>&1
EOF
within 60 ready worker1
