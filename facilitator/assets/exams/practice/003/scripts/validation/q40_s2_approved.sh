#!/bin/bash
# The other two requests are approved

bad=$(cat /tmp/exam/.denied-person) || exit 1
for person in mia noah lea; do
  [ $person = $bad ] && continue
  request=$(kubectl get csr "$(cat /tmp/exam/.request-$person)" -o json) || exit 1
  jq -e '[.status.conditions[]?.type] == ["Approved"] and (.status.certificate | length) > 0' <<< "$request" || exit 1
done
