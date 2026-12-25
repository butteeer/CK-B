#!/bin/bash
# The claim is bound to archive-disk

[ "$(kubectl get pvc records -n archive -o jsonpath='{.status.phase} {.spec.volumeName}')" = "Bound archive-disk" ]
