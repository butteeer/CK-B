#!/bin/bash
# Without an answer, images are refused

config=$(kubectl annotate --local -f /tmp/exam/image-policy/admission.yaml -o json checked=yes) || exit 1
jq -e 'any(.plugins[]; .name == "ImagePolicyWebhook" and .configuration.imagePolicy.defaultAllow == false and .configuration.imagePolicy.kubeConfigFile == "/etc/kubernetes/image-policy/backend.yaml")' <<< "$config"
