#!/bin/bash
# Question 11: Close an open kubelet

. "$(dirname "$0")/../vm.sh"
on worker2 <<'EOF' || { echo "ERROR: the kubelet of worker2 is not open"; exit 1; }
config=/var/lib/kubelet/config.yaml
sed -i -e '/^  anonymous:$/{n;s/false/true/}' -e 's/^  mode: .*/  mode: AlwaysAllow/' -e '/^readOnlyPort:/d' $config
echo 'readOnlyPort: 10255' >> $config
systemctl restart kubelet
for _ in $(seq 30); do
  curl -skf -m 5 https://127.0.0.1:10250/pods > /dev/null && curl -sf -m 5 http://127.0.0.1:10255/pods > /dev/null && exit 0
  sleep 2
done
exit 1
EOF
within 60 ready worker2
