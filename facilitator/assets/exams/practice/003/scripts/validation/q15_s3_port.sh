#!/bin/bash
# The open port is closed, and kernel settings are checked

config=$(kubectl annotate --local -f /tmp/exam/kubelet/config.yaml -o json checked=yes) || exit 1
jq -e '.readOnlyPort == 0 and .protectKernelDefaults == true and .cgroupDriver == "systemd" and .rotateCertificates == true and .clusterDNS == ["10.96.0.10"]' <<< "$config"
