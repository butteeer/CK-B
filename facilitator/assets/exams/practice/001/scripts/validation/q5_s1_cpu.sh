#!/bin/bash
# The CPU request is 100m

[ "$(kubectl get deployment reports -n reports -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" = "100m" ]
