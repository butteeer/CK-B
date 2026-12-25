#!/bin/bash
# Host name and Gateway are unchanged

route=$(kubectl get httproutes.gateway.networking.k8s.io player -n radio -o json) || exit 1
jq -e '.spec.hostnames == ["radio.example"] and [.spec.parentRefs[].name] == ["radio"] and (.spec.rules | length) == 2' <<< "$route"
