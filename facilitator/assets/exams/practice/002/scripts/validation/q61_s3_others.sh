#!/bin/bash
# The other names of the cluster still resolve

bash "$(dirname "$0")/q61_s1_alias.sh" || exit 1
for service in dns-alias/shop default/kubernetes; do
    namespace=${service%/*} name=${service#*/}
    address=$(kubectl get service "$name" -n "$namespace" -o jsonpath='{.spec.clusterIP}'); [ -n "$address" ] || exit 1
    kubectl exec probe -n dns-alias -- nslookup "$name.$namespace.svc.cluster.local" 2> /dev/null | grep -qwF "$address" || exit 1
done
