#!/bin/bash
# One available Pod is enough for the budget

budget=$(kubectl get poddisruptionbudget checkout -n checkout -o json) || exit 1
jq -e '.spec.selector.matchLabels.app == "checkout" and (.spec.minAvailable == 1 or .spec.minAvailable == "50%" or .spec.maxUnavailable == 1 or .spec.maxUnavailable == "50%")' <<< "$budget"
