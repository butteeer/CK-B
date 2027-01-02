#!/bin/bash
# The kubelet also starts after a restart of the machine

. "$(dirname "$0")/../vm.sh"
on worker1 <<< 'systemctl is-active -q kubelet && [ "$(systemctl is-enabled kubelet)" = enabled ]' || exit 1
within 90 ready worker1
