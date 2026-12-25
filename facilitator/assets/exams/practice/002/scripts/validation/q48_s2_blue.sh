#!/bin/bash
# The old version is kept with 0 Pods

[ "$(kubectl get deployment forum-blue forum-green -n forum -o jsonpath='{.items[*].spec.replicas}')" = "0 2" ]
