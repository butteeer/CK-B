#!/bin/bash
# Requests with the header go to player-next

route=$(kubectl get httproutes.gateway.networking.k8s.io player -n radio -o json) || exit 1
jq -e 'any(.spec.rules[]; all(.matches[]; [.headers[]? | [(.name | ascii_downcase), .value]] == [["x-preview", "yes"]]) and [.backendRefs[] | [.name, .port]] == [["player-next", 80]])' <<< "$route"
