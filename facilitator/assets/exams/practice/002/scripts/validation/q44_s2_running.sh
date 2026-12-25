#!/bin/bash
# Both containers are running, and tunnel started first

pods=$(kubectl get pods -n gateway-client -l app=client --field-selector status.phase=Running -o json) || exit 1
jq -e '[.items[] | select(.metadata.deletionTimestamp == null)] | length == 1 and (.[0].status | .containerStatuses[0].ready and .containerStatuses[0].name == "client" and any(.initContainerStatuses[]?; .name == "tunnel" and .ready) and
  (.initContainerStatuses[] | select(.name == "tunnel") | .state.running.startedAt) <= .containerStatuses[0].state.running.startedAt)' <<< "$pods"
