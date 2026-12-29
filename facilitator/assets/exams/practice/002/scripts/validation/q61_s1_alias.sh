#!/bin/bash
# shop.internal resolves to the address of the Service shop

address=$(kubectl get service shop -n dns-alias -o jsonpath='{.spec.clusterIP}'); [ -n "$address" ] || exit 1
kubectl exec probe -n dns-alias -- nslookup shop.internal 2> /dev/null | grep -qwF "$address"
