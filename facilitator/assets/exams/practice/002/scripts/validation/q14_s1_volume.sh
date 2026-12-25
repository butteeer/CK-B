#!/bin/bash
# The volume of the claim books is kept

volume=$(kubectl get pvc books -n accounts -o jsonpath='{.spec.volumeName}'); [ -n "$volume" ] || exit 1
[ "$(kubectl get pv "$volume" -o jsonpath='{.spec.persistentVolumeReclaimPolicy} {.status.phase}')" = "Retain Bound" ]
