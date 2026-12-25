#!/bin/bash
# The password is gone from the Deployment

object=$(kubectl get deployment mailer -n mailer -o json) || exit 1
jq -e '[.spec.template.spec.containers[].env[]? | select(.name == "SMTP_PASSWORD")] | length == 0' <<< "$object" > /dev/null || exit 1
jq -c .spec <<< "$object" | grep -q tidal-otter-91 && exit 1
exit 0
