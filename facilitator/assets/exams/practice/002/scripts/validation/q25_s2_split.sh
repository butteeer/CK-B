#!/bin/bash
# All others are split 95 to 5

route=$(kubectl get httproutes.gateway.networking.k8s.io player -n radio -o json) || exit 1
jq -e 'any(.spec.rules[]; all(.matches[]?; .headers == null) and ((.backendRefs | map({(.name): (.weight // 1)}) | add) as $w | ($w | length) == 2 and $w["player-next"] > 0 and $w.player == 19 * $w["player-next"]))' <<< "$route"
