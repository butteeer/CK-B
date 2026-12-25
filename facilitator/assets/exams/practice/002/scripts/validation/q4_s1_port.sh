#!/bin/bash
# The container port is named web

kubectl get deployment catalog -n catalog -o json | jq -e '.spec.template.spec.containers[0].ports // [] | any(.name == "web" and .containerPort == 80)'
