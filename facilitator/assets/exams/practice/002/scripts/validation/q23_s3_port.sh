#!/bin/bash
# Only port 5432 is open, in a single policy

policies=$(kubectl get networkpolicies -n payroll -o json) || exit 1
jq -e '(.items | length) == 1 and .items[0].metadata.name == "db" and all(.items[0].spec.ingress[]; [.ports[]?.port] == [5432])' <<< "$policies"
