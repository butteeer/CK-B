#!/bin/bash
# At least two Pods must stay available

[ "$(kubectl get pdb checkout-pdb -n checkout -o json | jq -r '.spec | "\(.minAvailable) \(.maxUnavailable)"')" = "2 null" ] ||
[ "$(kubectl get pdb checkout-pdb -n checkout -o json | jq -r '.spec | "\(.minAvailable) \(.maxUnavailable)"')" = "null 1" ]
