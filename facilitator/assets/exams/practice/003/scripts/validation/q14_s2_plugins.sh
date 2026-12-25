#!/bin/bash
# NodeRestriction is active together with the other plugins

pod=$(kubectl annotate --local -f /tmp/exam/apiserver/kube-apiserver.yaml -o json checked=yes) || exit 1
jq -e '[.spec.containers[0].command[] | select(startswith("--enable-admission-plugins=")) | split("=")[1] | split(",") | sort] == [["LimitRanger", "NodeRestriction", "PodSecurity"]]' <<< "$pod"
