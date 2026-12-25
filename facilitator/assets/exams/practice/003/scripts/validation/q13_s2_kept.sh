#!/bin/bash
# The other bindings are untouched

[ -z "$(kubectl get clusterrolebinding status-page --ignore-not-found -o name)" ] || exit 1
bindings=$(kubectl get clusterrolebinding system:public-info-viewer status-page-internal -o json) || exit 1
jq -e 'any(.items[]; .metadata.name == "system:public-info-viewer" and any(.subjects[]; .name == "system:unauthenticated"))' <<< "$bindings"
