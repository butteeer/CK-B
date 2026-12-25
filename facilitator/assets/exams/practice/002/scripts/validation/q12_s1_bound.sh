#!/bin/bash
# The claim billing is bound to billing-data

[ "$(kubectl get pvc billing -n billing -o jsonpath='{.status.phase} {.spec.volumeName}')" = "Bound billing-data" ]
