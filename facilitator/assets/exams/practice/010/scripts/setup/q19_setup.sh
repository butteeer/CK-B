#!/bin/bash
# Question 19: Change a kubelet setting for good

. "$(dirname "$0")/../vm.sh"
# Nothing to prepare: the cluster is healthy and has the default of 110 Pods
[ "$(k get nodes -o jsonpath='{.items[*].status.capacity.pods}')" = '110 110 110' ]
