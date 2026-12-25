#!/bin/bash
# orders can be reached, other namespaces cannot

kubectl get networkpolicy orders-only -n shopfront > /dev/null || exit 1
kubectl exec client -n shopfront -- wget -q -T 5 -O /dev/null http://web.orders || exit 1
kubectl exec client -n shopfront -- wget -q -T 5 -O /dev/null http://web.other && exit 1
exit 0
