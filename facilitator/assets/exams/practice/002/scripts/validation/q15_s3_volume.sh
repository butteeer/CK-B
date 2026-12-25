#!/bin/bash
# The volume was not changed

[ "$(kubectl get pv archive-disk -o jsonpath='{.status.phase} {.spec.capacity.storage} {.spec.accessModes[*]} {.spec.storageClassName}')" = "Bound 2Gi ReadWriteOnce manual" ]
