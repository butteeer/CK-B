#!/bin/bash
# tunnel is a sidecar with a startup probe

deployment=$(kubectl get deployment client -n gateway-client -o json) || exit 1
jq -e 'any(.spec.template.spec.initContainers[]?; .name == "tunnel" and .image == "busybox:1.36" and .restartPolicy == "Always" and (.startupProbe.exec.command | join(" ") | test("cat /tmp/ready")))' <<< "$deployment"
