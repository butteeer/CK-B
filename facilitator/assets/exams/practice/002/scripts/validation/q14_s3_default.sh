#!/bin/bash
# The default class is still local-path

classes=$(kubectl get storageclass -o json) || exit 1
jq -e 'any(.items[]; .metadata.name == "keep")' <<< "$classes" || exit 1
[ "$(jq -r '.items[] | select(.metadata.annotations["storageclass.kubernetes.io/is-default-class"] == "true") | .metadata.name' <<< "$classes")" = "local-path" ]
