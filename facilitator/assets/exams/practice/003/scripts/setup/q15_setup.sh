#!/bin/bash
# Question 15: Harden the settings of a kubelet

mkdir -p /tmp/exam/kubelet
cat > /tmp/exam/kubelet/config.yaml <<'EOF'
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
address: 0.0.0.0
authentication:
  anonymous:
    enabled: true
  webhook:
    enabled: false
  x509:
    clientCAFile: /etc/kubernetes/pki/ca.crt
authorization:
  mode: AlwaysAllow
cgroupDriver: systemd
clusterDNS:
  - 10.96.0.10
clusterDomain: cluster.local
readOnlyPort: 10255
rotateCertificates: true
EOF
