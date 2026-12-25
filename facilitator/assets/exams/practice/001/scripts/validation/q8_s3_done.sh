#!/bin/bash
# All 6 completions succeeded

[ "$(kubectl get job process-files -n batch -o jsonpath='{.status.succeeded}')" = "6" ]
