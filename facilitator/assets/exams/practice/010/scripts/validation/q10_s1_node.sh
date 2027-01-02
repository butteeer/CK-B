#!/bin/bash
# New containers on worker1 get the default filter

. "$(dirname "$0")/../vm.sh"
within 60 ready worker1 && test_pod worker1 || exit 1
k exec "$pod" -n default -- grep -qE '^Seccomp:[[:space:]]*2$' /proc/1/status
