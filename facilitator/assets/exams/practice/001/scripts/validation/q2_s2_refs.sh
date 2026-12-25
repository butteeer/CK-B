#!/bin/bash
# The variables are read from the Pod's own fields

refs=$(kubectl get pod whoami -n downward -o json | jq -r '.spec.containers[0].env[]? | "\(.name)=\(.valueFrom.fieldRef.fieldPath)"')
for ref in POD_NAME=metadata.name POD_IP=status.podIP NODE_NAME=spec.nodeName; do
  grep -qx "$ref" <<< "$refs" || exit 1
done
