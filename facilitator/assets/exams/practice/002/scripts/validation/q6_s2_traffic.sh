#!/bin/bash
# web can connect, jobs cannot

kubectl get networkpolicy db-access -n data > /dev/null || exit 1
kubectl exec client -n web -- wget -q -T 4 -O /dev/null http://db.data || exit 1
kubectl exec client -n jobs -- wget -q -T 4 -O /dev/null http://db.data && exit 1
exit 0
