#!/bin/bash
# The internal tools are closed to the outside

services=$(kubectl get services dashboard queue-admin -n office-tools -o json) || exit 1
jq -e '(.items | length) == 2 and all(.items[]; .spec.type == "ClusterIP" and (.spec.externalIPs // []) == [] and all(.spec.ports[]; .nodePort == null))' <<< "$services"
