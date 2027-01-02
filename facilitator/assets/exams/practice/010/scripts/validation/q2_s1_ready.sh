#!/bin/bash
# worker1 is ready and does not use swap

. "$(dirname "$0")/../vm.sh"
on worker1 <<< '[ -z "$(swapon --show --noheadings)" ] && systemctl is-active -q kubelet' || exit 1
within 90 ready worker1
