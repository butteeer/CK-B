#!/bin/bash
# The limit of the namespace is unchanged

quota=$(kubectl get resourcequotas -n render -o json) || exit 1
jq -e '(.items | length) == 1 and .items[0].spec.hard == {"limits.memory": "384Mi", "requests.memory": "384Mi"} and .items[0].status.used["limits.memory"] == "384Mi"' <<< "$quota"
