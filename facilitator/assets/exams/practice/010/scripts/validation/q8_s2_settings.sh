#!/bin/bash
# All settings of the old file are still there

. "$(dirname "$0")/../vm.sh"
# Every way to write the YAML is fine
config=$(on cp1 <<'EOF'
cd /home/candidate && python3 -c '
import json, sys, yaml
for part in yaml.safe_load_all(open("kubeadm-new.yaml")):
    if part and part.get("kind") == "ClusterConfiguration": print(json.dumps(part))'
EOF
) || exit 1
has '
  def args: [.extraArgs[]? | {(.name): .value}] | add;
  .apiVersion == "kubeadm.k8s.io/v1beta4" and .clusterName == "harbor" and .kubernetesVersion == "v1.36.8"
  and .networking.podSubnet == "10.50.0.0/16"
  and (.apiServer | args) == {"event-ttl": "3h", "profiling": "false"}
  and (.controllerManager | args) == {"terminated-pod-gc-threshold": "200"}' <<< "$config"
