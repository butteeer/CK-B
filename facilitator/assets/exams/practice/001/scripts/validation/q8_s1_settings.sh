#!/bin/bash
# The Job has 6 completions and 2 parallel Pods

[ "$(kubectl get job process-files -n batch -o jsonpath='{.spec.completions} {.spec.parallelism}')" = "6 2" ]
