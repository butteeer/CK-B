#!/bin/bash
# The namespace is gone

kubectl get --raw /readyz > /dev/null || exit 1
[ -z "$(kubectl get namespace old-project --ignore-not-found -o name)" ]
