#!/bin/bash
# Both containers use the right profile

pod=$(kubectl apply --dry-run=server -f /tmp/exam/apparmor/pod.yaml -o json 2> /dev/null) || exit 1
jq -e '.metadata.namespace == "scans" and ([.spec.containers[] | {(.name): .securityContext.appArmorProfile}] | add) == {"scanner": {"type": "Localhost", "localhostProfile": "scanner-readonly"}, "report": {"type": "RuntimeDefault"}}' <<< "$pod"
