#!/bin/bash
# Question 25: Find out which network plugin a node really uses

. "$(dirname "$0")/../vm.sh"
mkdir -p /tmp/exam/network || exit 1
# What is left of two other plugins. The container runtime does not use these files: one comes
# later in the alphabet than the file of Calico, and the other one has an unknown ending.
on worker1 <<'EOF' || { echo "ERROR: the files of the old plugins could not be written"; exit 1; }
cd /etc/cni/net.d && [ -s 10-calico.conflist ] || exit 1
cat > 20-flannel.conflist <<'JSON'
{
  "name": "cbr0",
  "cniVersion": "1.0.0",
  "plugins": [
    {
      "type": "flannel",
      "delegate": {"hairpinMode": true, "isDefaultGateway": true}
    },
    {
      "type": "portmap",
      "capabilities": {"portMappings": true}
    }
  ]
}
JSON
cat > 00-weave.conflist.old <<'JSON'
{
  "name": "weave",
  "cniVersion": "1.0.0",
  "plugins": [
    {
      "name": "weave",
      "type": "weave-net",
      "hairpinMode": true
    }
  ]
}
JSON
EOF
loaded() { on worker1 <<< 'crictl info' | has '.cniconfig.Networks[] | select(.IFName == "eth0") | .Config.Plugins[0].Network.type == "calico"'; }
within 30 loaded || { echo "ERROR: worker1 does not use its network plugin anymore"; exit 1; }
