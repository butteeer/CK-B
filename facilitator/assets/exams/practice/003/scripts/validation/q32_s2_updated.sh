#!/bin/bash
# Only the affected Deployments have the new image

deployments=$(kubectl get deployments -n storefront -o json) || exit 1
jq -e --rawfile affected /tmp/exam/.affected '($affected | split("\n")) as $names | (.items | length) == 3 and all(.items[]; .status.readyReplicas == 1 and .spec.template.spec.containers[0].image == (if (.metadata.name | IN($names[])) then "nginx:1.27-alpine" else "nginx:1.20.1-alpine" end))' <<< "$deployments"
