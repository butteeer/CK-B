#!/bin/bash
# Question 20: Correct what a CIS scan finds on the control plane

. "$(dirname "$0")/../vm.sh"
package=$(download https://github.com/aquasecurity/kube-bench/releases/download/v0.17.0/kube-bench_0.17.0_linux_amd64.deb \
  b27cf4a73bcb411dfa17da14ae219c52b4be2825d623677c62c46fcd7fdc609a) || { echo "ERROR: kube-bench could not be downloaded"; exit 1; }
send "$package" cp1 /tmp/kube-bench.deb
on cp1 <<'EOF'
dpkg -i /tmp/kube-bench.deb > /dev/null && rm /tmp/kube-bench.deb || exit 1
chmod 644 /etc/kubernetes/scheduler.conf /var/lib/kubelet/config.yaml
! kube-bench run --benchmark cis-2.0 --targets master,node --check 1.1.15,1.3.2,1.4.1,4.1.9 | grep -q '^\[PASS\]'
EOF
