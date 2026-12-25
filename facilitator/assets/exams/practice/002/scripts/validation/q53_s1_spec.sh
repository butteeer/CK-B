#!/bin/bash
# The Pod has the DNS settings

pod=$(kubectl get pod resolver -n tools -o json) || exit 1
address=$(kubectl get service kube-dns -n kube-system -o jsonpath='{.spec.clusterIP}'); [ -n "$address" ] || exit 1
jq -e --arg address "$address" '.spec.dnsPolicy == "None" and .spec.dnsConfig.nameservers == [$address] and .spec.dnsConfig.searches == ["tools.svc.cluster.local"] and .spec.dnsConfig.options == [{"name": "ndots", "value": "2"}]' <<< "$pod"
