#!/bin/bash
# The controller manager and the scheduler run without profiling

. "$(dirname "$0")/../vm.sh"
on cp1 <<'EOF'
# The running processes count, not the files. They need some time to start again.
for _ in $(seq 20); do
  good=0
  for name in kube-controller-manager kube-scheduler; do
    grep -q -- '--profiling=false' /etc/kubernetes/manifests/$name.yaml || exit 1
    tr '\0' '\n' < "/proc/$(pgrep -xo "${name:0:15}")/cmdline" 2> /dev/null | grep -qx -- --profiling=false && good=$((good + 1))
  done
  [ $good = 2 ] && curl -skf -m 3 https://127.0.0.1:10257/healthz > /dev/null && curl -skf -m 3 https://127.0.0.1:10259/livez > /dev/null && exit 0
  sleep 2
done
exit 1
EOF
