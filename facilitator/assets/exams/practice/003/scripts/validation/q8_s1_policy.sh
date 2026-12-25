#!/bin/bash
# Policy and binding exist, and the binding denies

[ "$(kubectl get validatingadmissionpolicybinding trusted-images -o jsonpath='{.spec.policyName}')" = "trusted-images" ] || exit 1
kubectl get validatingadmissionpolicy trusted-images > /dev/null || exit 1
kubectl get validatingadmissionpolicybinding trusted-images -o jsonpath='{.spec.validationActions}' | grep -q Deny
