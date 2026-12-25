#!/bin/bash
# The start page still comes from the ConfigMap

deployment=$(kubectl get deployment landing -n landing -o json) || exit 1
jq -e '.spec.template.spec as $pod | $pod.containers[0].image == "nginx:1.27-alpine" and any($pod.containers[0].volumeMounts[]; .mountPath == "/usr/share/nginx/html/index.html" and .subPath == "index.html" and (.name as $name | any($pod.volumes[]; .name == $name and .configMap.name == "start-page")))' <<< "$deployment"
