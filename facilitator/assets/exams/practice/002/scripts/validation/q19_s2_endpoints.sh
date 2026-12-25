#!/bin/bash
# It knows the address and port of the database

address=$(tr -d '[:space:]' < /tmp/exam/database/address.txt); [ -n "$address" ] || exit 1
slices=$(kubectl get endpointslices -n orders -l kubernetes.io/service-name=legacy-db -o json) || exit 1
jq -e --arg address "$address" 'any(.items[]; any(.endpoints[]?.addresses[]; . == $address) and any(.ports[]?; .port == 8900))' <<< "$slices"
