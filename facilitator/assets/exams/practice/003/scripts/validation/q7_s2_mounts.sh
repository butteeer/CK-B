#!/bin/bash
# Only the two folders are writable

object=$(kubectl get deployment pages -n static -o json) || exit 1
jq -e '.spec.template.spec | [.volumes[]? | select(.emptyDir) | .name] as $empty | [.containers[0].volumeMounts[]? | select(.name | IN($empty[])) | .mountPath | rtrimstr("/")] | sort == ["/var/cache/nginx", "/var/run"]' <<< "$object"
