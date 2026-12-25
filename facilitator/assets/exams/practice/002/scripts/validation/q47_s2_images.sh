#!/bin/bash
# The images are correct

expected=$(kubectl get pods -n gallery -o json | jq -r '.items[].spec.containers[].image' | sort -u); [ -n "$expected" ] || exit 1
[ "$(cat /tmp/exam/facts/images.txt)" = "$expected" ]
