#!/bin/bash
# Pod whoami is running

[ "$(kubectl get pod whoami -n downward -o jsonpath='{.status.phase}')" = "Running" ]
