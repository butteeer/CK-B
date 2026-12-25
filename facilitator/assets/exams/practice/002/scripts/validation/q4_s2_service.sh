#!/bin/bash
# The Service uses the port name and node port 30180

service=$(kubectl get service catalog -n catalog -o json) || exit 1
jq -e '.spec.type == "NodePort" and (.spec.ports | any(.port == 8080 and .targetPort == "web" and .nodePort == 30180))' <<< "$service"
