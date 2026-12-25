#!/bin/bash
# Users who are not signed in may not list Pods or Services

allowed() {
  kubectl create -o json -f - <<EOF | jq -r .status.allowed
{"apiVersion": "authorization.k8s.io/v1", "kind": "SubjectAccessReview", "spec": {"user": "system:anonymous", "groups": ["system:unauthenticated"], "resourceAttributes": {"verb": "list", "resource": "$1"}}}
EOF
}
[ "$(allowed pods)" = false ] && [ "$(allowed services)" = false ]
