#!/bin/bash
# The Pods of untrusted run on the kernel of gVisor

. "$(dirname "$0")/../vm.sh"
k get runtimeclass gvisor -o name > /dev/null || exit 1
timeout 60 kubectl rollout status deployment untrusted -n sandbox --timeout=50s > /dev/null || exit 1
pods=$(pods_of sandbox untrusted) || exit 1
for pod in $pods; do
  k exec "$pod" -n sandbox -- dmesg | grep -qi gvisor || exit 1
done
