#!/bin/bash
# The DNS Service has working endpoints

[ "$(kubectl get endpointslices -n kube-system -l kubernetes.io/service-name=kube-dns -o json | jq '[.items[].endpoints[]? | select(.conditions.ready)] | length')" -ge 1 ]
