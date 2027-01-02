#!/bin/bash
# New Pods get a node, and the Pods of harvest run

. "$(dirname "$0")/../vm.sh"
# As long as the API server refuses the scheduler, waiting would not help
on cp1 <<< 'kubectl --kubeconfig /etc/kubernetes/scheduler.conf --request-timeout=10s auth whoami > /dev/null 2>&1' || exit 1
# A new Pod without a node, so that Pods placed by hand do not count
pod=check-$RANDOM$RANDOM
trap 'k delete pod "$pod" -n default --force --grace-period=0 > /dev/null 2>&1' EXIT
k run "$pod" -n default --image=busybox:1.36 --restart=Never -- sleep 600 > /dev/null || exit 1
placed() { [ -n "$(k get pod "$pod" -n default -o jsonpath='{.spec.nodeName}')" ]; }
running() { [ "$(k get deployment harvest -n farm -o jsonpath='{.status.readyReplicas}')" = 2 ]; }
# After several restarts, Kubernetes waits before the next one
within 60 placed && within 30 running
