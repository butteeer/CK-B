#!/bin/bash
# worker1 runs the original program again

. "$(dirname "$0")/../vm.sh"
# The same program on another node is the original
original=$(on worker2 <<< 'sha256sum < /usr/bin/kubelet') && [ -n "$original" ] || exit 1
running() { [ "$(on worker1 <<< 'sha256sum < /usr/bin/kubelet; sha256sum < "/proc/$(pgrep -xo kubelet)/exe"')" = "$original"$'\n'"$original" ]; }
within 5 running && within 60 ready worker1
