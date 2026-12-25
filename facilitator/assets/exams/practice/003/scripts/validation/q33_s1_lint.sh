#!/bin/bash
# KubeLinter finds no more problems

cd /tmp/exam/lint || exit 1
grep -q 'kube-linter.io' feedback.yaml && exit 1
[ "$(kubectl apply --dry-run=server -f feedback.yaml -o name 2> /dev/null | wc -l)" = 2 ] || exit 1
grep -q 'privileged: true' feedback.yaml && exit 1
docker run --rm -v /tmp/exam/lint:/lint stackrox/kube-linter:v0.8.3 lint /lint/feedback.yaml > /dev/null 2>&1
