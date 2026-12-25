#!/bin/bash
# The container runs as user 1000

[ "$(kubectl exec deployment/signer -n vault -- id -u)" = "1000" ]
