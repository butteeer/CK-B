#!/bin/bash
# PodDisruptionBudget checkout-pdb covers the checkout Pods

[ "$(kubectl get pdb checkout-pdb -n checkout -o json | jq -c .spec.selector.matchLabels)" = '{"app":"checkout"}' ]
