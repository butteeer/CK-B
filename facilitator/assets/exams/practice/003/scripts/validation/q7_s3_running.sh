#!/bin/bash
# nginx runs and its files cannot be changed

[ "$(kubectl get deployment pages -n static -o jsonpath='{.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem}')" = "true" ] || exit 1
kubectl rollout status deployment pages -n static --timeout=20s || exit 1
kubectl exec deployment/pages -n static -- touch /usr/share/nginx/html/x 2> /dev/null && exit 1
exit 0
