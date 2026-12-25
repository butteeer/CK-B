#!/bin/bash
# Controller manager and scheduler are hardened

cd /tmp/exam/cis/node/etc/kubernetes/manifests || exit 1
manager=$(kubectl annotate --local -f kube-controller-manager.yaml -o json checked=yes) || exit 1
scheduler=$(kubectl annotate --local -f kube-scheduler.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0].command as $command | [$command[] | select(test("^--profiling"))] == ["--profiling=false"] and [$command[] | select(test("^--bind-address"))] == ["--bind-address=127.0.0.1"] and any($command[]; . == "--use-service-account-credentials=true")' <<< "$manager" || exit 1
jq -e '[.spec.containers[0].command[] | select(test("^--profiling"))] == ["--profiling=false"]' <<< "$scheduler"
