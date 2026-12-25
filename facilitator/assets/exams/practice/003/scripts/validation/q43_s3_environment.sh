#!/bin/bash
# The Secret is not in the environment

deployment=$(kubectl get deployment sender -n mailing -o json) || exit 1
jq -e '.status.readyReplicas == 1 and .status.updatedReplicas == 1 and (.spec.template.spec | .containers[0] | (.envFrom // []) == [] and all(.env[]?; .valueFrom.secretKeyRef == null)) and .spec.template.spec.securityContext == {"runAsUser": 10001, "runAsGroup": 10001, "fsGroup": 10001}' <<< "$deployment" || exit 1
! kubectl exec deployment/sender -n mailing -- env | grep -q '^SMTP_'
