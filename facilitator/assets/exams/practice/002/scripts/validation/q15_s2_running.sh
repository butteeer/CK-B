#!/bin/bash
# The Deployment has a ready Pod

[ "$(kubectl get deployment records -n archive -o jsonpath='{.status.readyReplicas}')" = "1" ]
