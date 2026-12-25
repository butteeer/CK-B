#!/bin/bash
# Both mistakes are gone and all other settings are unchanged

config=$(kubectl annotate --local -f /tmp/exam/depot-3/config.yaml -o json checked=yes) || exit 1
jq -e '.authentication.x509.clientCAFile != "/etc/kubernetes/ca.crt" and .containerRuntimeEndpoint != "unix:///run/containerd.sock"
  and .authentication.anonymous.enabled == false and .authentication.webhook.enabled == true and .authorization.mode == "Webhook"
  and .cgroupDriver == "systemd" and .clusterDNS == ["10.96.0.10"] and .clusterDomain == "cluster.local" and .maxPods == 80
  and .staticPodPath == "/etc/kubernetes/manifests"' <<< "$config"
