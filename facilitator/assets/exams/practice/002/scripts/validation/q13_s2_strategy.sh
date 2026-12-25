#!/bin/bash
# Updates add 1 Pod at most and keep all Pods available

[ "$(kubectl get deployment portal -n release -o jsonpath='{.spec.strategy.rollingUpdate.maxSurge} {.spec.strategy.rollingUpdate.maxUnavailable}')" = "1 0" ]
