#!/bin/bash
# The Service only has the Pods of the Deployment cart

slices=$(kubectl get endpointslices -n storefront -l kubernetes.io/service-name=cart -o json) || exit 1
used=$(jq -r '.items[].endpoints[]?.targetRef.name' <<< "$slices" | sort)
[ -n "$used" ] && [ "$used" = "$(kubectl get pods -n storefront -l app=cart,part=web -o jsonpath='{range .items[*]}{.metadata.name}{"\n"}{end}' | sort)" ]
