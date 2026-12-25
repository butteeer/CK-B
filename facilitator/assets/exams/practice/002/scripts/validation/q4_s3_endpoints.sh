#!/bin/bash
# Both Pods receive traffic

[ "$(kubectl get endpointslices -n catalog -l kubernetes.io/service-name=catalog -o json | jq '[.items[] | select(any(.ports[]?; .port == 80)) | .endpoints[]? | select(.conditions.ready)] | length')" = "2" ]
