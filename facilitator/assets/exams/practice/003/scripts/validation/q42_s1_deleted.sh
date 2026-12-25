#!/bin/bash
# Only the Deployments that violate the standard are gone

[ "$(kubectl get deployments -n legacy -o jsonpath='{range .items[*]}{.metadata.name}={.status.readyReplicas} {end}')" = "billing=1 proxy=1 wiki=1 " ]
