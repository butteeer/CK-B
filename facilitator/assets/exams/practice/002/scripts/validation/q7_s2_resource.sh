#!/bin/bash
# The resource orders has the right values

[ "$(kubectl get managedstores.platform.example orders -n platform -o jsonpath='{.spec.engineType} {.spec.memberCount} {.spec.volumeSize}')" = "postgres 2 10Gi" ]
