#!/bin/bash
# The Service is headless and does not wait for ready Pods

service=$(kubectl get service peers -n raft -o json) || exit 1
jq -e '.spec.clusterIP == "None" and .spec.publishNotReadyAddresses == true and .spec.selector == {"app": "members"}' <<< "$service"
