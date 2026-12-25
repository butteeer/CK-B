#!/bin/bash
# The dangerous request is denied

name=$(cat "/tmp/exam/.request-$(cat /tmp/exam/.denied-person)") || exit 1
[ "$(kubectl get csr "$name" -o jsonpath='{.status.conditions[*].type}')" = Denied ]
