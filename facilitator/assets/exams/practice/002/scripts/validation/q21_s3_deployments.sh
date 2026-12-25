#!/bin/bash
# Both Deployments are unchanged

pods=$(kubectl get deployments cart cart-import -n storefront -o json) || exit 1
jq -e '[.items[] | [.metadata.name, .spec.replicas, .spec.template.metadata.labels.app, .spec.template.metadata.labels.part]] == [["cart", 2, "cart", "web"], ["cart-import", 1, "cart", "import"]]' <<< "$pods" || exit 1
[ "$(kubectl get endpointslices -n storefront -l kubernetes.io/service-name=cart -o json | jq '[.items[].endpoints[]?] | length')" = 2 ]
