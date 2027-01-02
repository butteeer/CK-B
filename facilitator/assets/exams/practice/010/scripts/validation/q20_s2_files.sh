#!/bin/bash
# Only root can read the two files

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
for file in /etc/kubernetes/scheduler.conf /var/lib/kubelet/config.yaml; do
  [ -s $file ] && [ "$(stat -c %U:%G $file)" = root:root ] && [ $((8#$(stat -c %a $file) & 8#177)) = 0 ] || exit 1
done
EOF
