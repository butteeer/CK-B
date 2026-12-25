#!/bin/bash
# Each Pod gets its own index

[ "$(kubectl get job process-files -n batch -o jsonpath='{.spec.completionMode}')" = "Indexed" ]
