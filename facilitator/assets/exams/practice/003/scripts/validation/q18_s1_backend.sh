#!/bin/bash
# The address of the service is set

config=$(kubectl config view --kubeconfig=/tmp/exam/image-policy/backend.yaml -o json) || exit 1
jq -e '.clusters[0].cluster.server == "https://images.guard.example:8443/check"' <<< "$config"
