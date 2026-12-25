#!/bin/bash
# The Service has 5 Pods, one of them running v2

[ "$(kubectl get service shop -n canary -o json | jq -c .spec.selector)" = '{"app":"shop"}' ] || exit 1
[ "$(kubectl get endpointslices -n canary -l kubernetes.io/service-name=shop -o json | jq '[.items[].endpoints[]? | select(.conditions.ready)] | length')" = "5" ] || exit 1
[ "$(kubectl get pods -n canary -l app=shop,version=v2 --no-headers | wc -l)" = "1" ]
