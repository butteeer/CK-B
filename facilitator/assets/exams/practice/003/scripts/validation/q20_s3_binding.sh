#!/bin/bash
# Only the ClusterRoleBinding of the attacker is gone

left=$(kubectl get clusterrolebindings -o json | jq -r '.items[].metadata.name' | grep -xE 'node-metrics-viewer|node-metrics-sync|addon-health-check|kube-dns-refresh') || exit 1
[ "$(wc -l <<< "$left")" = 3 ] && ! grep -qxF "$(cat /tmp/exam/.door)" <<< "$left"
