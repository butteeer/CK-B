#!/bin/bash
# The kubelet runs and worker1 is ready

. "$(dirname "$0")/../vm.sh"
on worker1 <<< 'systemctl is-active -q kubelet' || exit 1
within 90 ready worker1
