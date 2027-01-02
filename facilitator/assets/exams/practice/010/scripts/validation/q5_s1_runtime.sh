#!/bin/bash
# containerd answers the kubelet and worker2 is ready

. "$(dirname "$0")/../vm.sh"
on worker2 <<< 'timeout 20 crictl info > /dev/null 2>&1' || exit 1
within 90 ready worker2
