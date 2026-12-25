#!/bin/bash
# The file configures the plugin PodSecurity

config=$(kubectl annotate --local -f /tmp/exam/pod-security/admission.yaml -o json checked=yes) || exit 1
jq -e '.apiVersion == "apiserver.config.k8s.io/v1" and .kind == "AdmissionConfiguration" and (.plugins | length) == 1 and .plugins[0].name == "PodSecurity" and .plugins[0].configuration.kind == "PodSecurityConfiguration" and .plugins[0].configuration.apiVersion == "pod-security.admission.config.k8s.io/v1"' <<< "$config"
