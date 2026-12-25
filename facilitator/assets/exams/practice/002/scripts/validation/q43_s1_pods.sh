#!/bin/bash
# Only broker-2 runs the new image

image() { kubectl get pod "$1" -n broker -o jsonpath='{.spec.containers[0].image} {.status.phase}'; }
[ "$(image broker-2)" = "nginx:1.27-alpine Running" ] && [ "$(image broker-1)" = "nginx:1.26-alpine Running" ] && [ "$(image broker-0)" = "nginx:1.26-alpine Running" ]
