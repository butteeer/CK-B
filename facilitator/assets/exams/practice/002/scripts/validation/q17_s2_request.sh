#!/bin/bash
# The container requests 50m CPU

[ "$(kubectl get deployment thumbnails -n media -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu}')" = "50m" ]
