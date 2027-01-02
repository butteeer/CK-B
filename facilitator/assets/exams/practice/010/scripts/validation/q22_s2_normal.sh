#!/bin/bash
# Other Pods on worker2 still use the kernel of the node

. "$(dirname "$0")/../vm.sh"
# Without the new runtime, this would be true from the start
on worker2 <<< 'timeout 20 crictl info' | has '[.. | objects | .runtimes? | objects | has("runsc")] | any' || exit 1
test_pod worker2 || exit 1
kernel=$(k get node worker2 -o jsonpath='{.status.nodeInfo.kernelVersion}')
[ -n "$kernel" ] && [ "$(k exec "$pod" -n default -- uname -r)" = "$kernel" ]
