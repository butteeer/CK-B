#!/bin/bash
# The certificate gets the new name and keeps the old ones

. "$(dirname "$0")/../vm.sh"
# Every way to write the YAML is fine
config=$(on cp1 <<'EOF'
cd /home/candidate && python3 -c '
import json, sys, yaml
for part in yaml.safe_load_all(open("kubeadm-new.yaml")):
    if part and part.get("kind") == "ClusterConfiguration": print(json.dumps(part))'
EOF
) || exit 1
has '(.apiServer.certSANs | sort) == ["192.168.40.10", "harbor.example.com", "k8s.example.com"]' <<< "$config"
