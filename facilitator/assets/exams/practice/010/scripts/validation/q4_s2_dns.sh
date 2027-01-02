#!/bin/bash
# New Pods on worker1 use the DNS of the cluster

. "$(dirname "$0")/../vm.sh"
on worker1 <<< '[ "$(curl -s -m 5 http://127.0.0.1:10248/healthz)" = ok ]' || exit 1
within 90 ready worker1 && test_pod worker1 || exit 1
dns=$(k get service kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}')
[ -n "$dns" ] && k exec "$pod" -n default -- grep -qx "nameserver $dns" /etc/resolv.conf
