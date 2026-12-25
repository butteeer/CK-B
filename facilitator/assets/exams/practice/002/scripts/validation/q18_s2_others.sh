#!/bin/bash
# Names of the cluster still resolve

kubectl exec probe -n corp -- nslookup intranet.corp.example 2> /dev/null | grep -q '10\.20\.30\.40' || exit 1
address=$(kubectl get service kubernetes -n default -o jsonpath='{.spec.clusterIP}'); [ -n "$address" ] || exit 1
kubectl exec probe -n corp -- nslookup kubernetes.default.svc.cluster.local 2> /dev/null | grep -qF "$address"
