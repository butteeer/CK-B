#!/bin/bash
# The Pod is running

[ "$(kubectl get deployment reports -n reports -o jsonpath='{.status.readyReplicas}')" = "1" ]
