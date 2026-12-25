#!/bin/bash
# The type has the right names

crd=$(kubectl get crd greenhouses.farm.example -o json) || exit 1
jq -e '.spec.scope == "Namespaced" and .spec.names.kind == "Greenhouse" and .spec.names.shortNames == ["gh"] and any(.spec.versions[]; .name == "v1" and .served and .storage)' <<< "$crd"
