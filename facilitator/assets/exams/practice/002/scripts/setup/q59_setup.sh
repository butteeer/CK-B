#!/bin/bash
# Question 59: Find out why a node does not come back

mkdir -p /tmp/exam/depot-3
cd /tmp/exam/depot-3 || exit 1
cat > config.yaml <<'EOF'
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
authentication:
  anonymous:
    enabled: false
  webhook:
    enabled: true
  x509:
    clientCAFile: /etc/kubernetes/ca.crt
authorization:
  mode: Webhook
cgroupDriver: systemd
clusterDNS:
  - 10.96.0.10
clusterDomain: cluster.local
containerRuntimeEndpoint: unix:///run/containerd.sock
maxPods: 80
staticPodPath: /etc/kubernetes/manifests
EOF
cat > kubelet.log <<'EOF'
06:12:03 depot-3 systemd[1]: Started kubelet: The Kubernetes Node Agent.
06:12:03 depot-3 kubelet[1840]: I server.go: "Golang settings" GOGC="" GOMAXPROCS="" GOTRACEBACK=""
06:12:03 depot-3 kubelet[1840]: E run.go: "command failed" err="failed to construct kubelet dependencies: unable to load client CA file /etc/kubernetes/ca.crt: open /etc/kubernetes/ca.crt: no such file or directory"
06:12:03 depot-3 systemd[1]: kubelet.service: Main process exited, code=exited, status=1/FAILURE
06:12:13 depot-3 systemd[1]: kubelet.service: Scheduled restart job, restart counter is at 1.
06:19:40 depot-3 systemd[1]: Started kubelet: The Kubernetes Node Agent.
06:19:40 depot-3 kubelet[2215]: I server.go: "Started with a different configuration for a test" clientCAFile="(none)"
06:19:40 depot-3 kubelet[2215]: I server.go: "Using cgroup driver" cgroupDriver="systemd"
06:19:41 depot-3 kubelet[2215]: E run.go: "command failed" err="failed to run Kubelet: validate service connection: validate CRI v1 runtime API for endpoint \"unix:///run/containerd.sock\": rpc error: code = Unavailable desc = connection error: dial unix /run/containerd.sock: connect: no such file or directory"
06:19:41 depot-3 systemd[1]: kubelet.service: Main process exited, code=exited, status=1/FAILURE
EOF
cat > files.txt <<'EOF'
/etc/kubernetes/kubelet.conf
/etc/kubernetes/manifests
/etc/kubernetes/pki/ca.crt
/run/containerd/containerd.sock
/run/containerd/containerd.sock.ttrpc
/var/lib/kubelet/config.yaml
/var/lib/kubelet/pki/kubelet-client-current.pem
EOF
