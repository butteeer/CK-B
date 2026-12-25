#!/bin/bash
# The newest Pod is correct

expected=$(kubectl get pods -n gallery --sort-by=.metadata.creationTimestamp -o json | jq -r '.items[-1].metadata.name'); [ -n "$expected" ] || exit 1
[ "$(sed 's#.*/##' /tmp/exam/facts/newest.txt | tr -d '[:space:]')" = "$expected" ]
