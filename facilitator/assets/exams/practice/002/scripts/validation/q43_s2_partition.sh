#!/bin/bash
# The StatefulSet holds back the update of the others

set=$(kubectl get statefulset broker -n broker -o json) || exit 1
jq -e '.spec.replicas == 3 and .spec.updateStrategy.type == "RollingUpdate" and .spec.updateStrategy.rollingUpdate.partition == 2 and .spec.template.spec.containers[0].image == "nginx:1.27-alpine"' <<< "$set"
