#!/bin/bash
# shop-api is ready and gets the password from the Secret

deployment=$(kubectl get deployment shop-api -n shop -o json) || exit 1
jq -e '.status.readyReplicas == 1 and (.status.updatedReplicas == 1) and any(.spec.template.spec.containers[0].env[]; .name == "DB_PASSWORD" and .valueFrom.secretKeyRef.name == "shop-db" and .valueFrom.secretKeyRef.key == "password")' <<< "$deployment"
