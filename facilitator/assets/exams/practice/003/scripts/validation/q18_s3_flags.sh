#!/bin/bash
# The API server uses the plugin and its configuration

pod=$(kubectl annotate --local -f /tmp/exam/image-policy/kube-apiserver.yaml -o json checked=yes) || exit 1
jq -e '.spec.containers[0].command as $command | [$command[] | select(startswith("--enable-admission-plugins=")) | split("=")[1] | split(",") | sort] == [["ImagePolicyWebhook", "NodeRestriction"]] and any($command[]; . == "--admission-control-config-file=/etc/kubernetes/image-policy/admission.yaml")' <<< "$pod"
