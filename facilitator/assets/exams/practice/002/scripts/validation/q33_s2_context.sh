#!/bin/bash
# The context ops is used automatically and is complete

config=$(kubectl config view --raw --kubeconfig=/tmp/exam/kubeconfig/ops.yaml -o json) || exit 1
jq -e '."current-context" == "ops" and any(.contexts[]; .name == "ops" and .context.cluster == "practice" and .context.user == "ops-admin") and any(.users[]; .name == "ops-admin")' <<< "$config"
