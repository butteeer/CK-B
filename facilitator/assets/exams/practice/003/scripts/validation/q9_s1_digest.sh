#!/bin/bash
# The Deployment uses the digest of the running image

digest=$(cat /tmp/exam/.gateway-digest); [ -n "$digest" ] || exit 1
kubectl get deployment gateway -n pinned -o jsonpath='{.spec.template.spec.containers[0].image}' | grep -qE "^(docker\.io/(library/)?)?nginx(:[^@]+)?@$digest$"
