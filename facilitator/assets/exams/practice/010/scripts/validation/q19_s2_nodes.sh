#!/bin/bash
# Every node runs at most 60 Pods and is ready

. "$(dirname "$0")/../vm.sh"
changed() { [ "$(k get nodes -o jsonpath='{.items[*].status.capacity.pods}')" = '60 60 60' ]; }
all_ready() { for node in cp1 worker1 worker2; do ready $node || return 1; done; }
within 20 changed && within 60 all_ready
