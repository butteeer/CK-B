#!/bin/bash
# The container has both settings

. "$(dirname "$0")/../vm.sh"
# A Pod that the kubelet has started from a file has this annotation
mirror() {
  k get pod beacon-worker1 -n default -o json | has '
    .metadata.annotations["kubernetes.io/config.mirror"] != null and .status.containerStatuses[0].ready'
}
within 5 mirror || exit 1
env=$(k exec beacon-worker1 -n default -- env) || exit 1
grep -qx MODE=quiet <<< "$env" && grep -qx INTERVAL=30 <<< "$env"
