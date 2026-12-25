#!/bin/bash
# The ConfigMap has the value that is needed

[ "$(kubectl get configmap ledger-config -n startup -o jsonpath='{.data.MODE}')" = "live" ]
