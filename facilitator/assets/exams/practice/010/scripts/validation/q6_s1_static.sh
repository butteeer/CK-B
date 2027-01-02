#!/bin/bash
# The kubelet of worker1 runs the Pod by itself

. "$(dirname "$0")/../vm.sh"
# A Pod that the kubelet has started from a file has this annotation
mirror() {
  k get pod beacon-worker1 -n default -o json | has '
    .metadata.annotations["kubernetes.io/config.mirror"] != null and .status.containerStatuses[0].ready'
}
within 15 mirror
