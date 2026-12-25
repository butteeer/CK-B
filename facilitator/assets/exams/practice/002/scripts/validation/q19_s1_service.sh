#!/bin/bash
# The Service has no selector and offers port 5432

service=$(kubectl get service legacy-db -n orders -o json) || exit 1
jq -e '(.spec.selector // {}) == {} and .spec.type == "ClusterIP" and any(.spec.ports[]; .port == 5432)' <<< "$service"
