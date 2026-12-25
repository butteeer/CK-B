#!/bin/bash
# Question 14: Harden the settings of an API server

mkdir -p /tmp/exam/apiserver
cat > /tmp/exam/apiserver/kube-apiserver.yaml <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: kube-apiserver
  namespace: kube-system
  labels:
    component: kube-apiserver
    tier: control-plane
spec:
  hostNetwork: true
  priorityClassName: system-node-critical
  containers:
    - name: kube-apiserver
      image: registry.k8s.io/kube-apiserver:v1.31.5
      command:
        - kube-apiserver
        - --advertise-address=10.0.0.10
        - --allow-privileged=true
        - --anonymous-auth=true
        - --authorization-mode=AlwaysAllow
        - --enable-admission-plugins=PodSecurity,LimitRanger
        - --client-ca-file=/etc/kubernetes/pki/ca.crt
        - --etcd-servers=https://127.0.0.1:2379
        - --secure-port=6443
        - --service-cluster-ip-range=10.96.0.0/12
        - --tls-cert-file=/etc/kubernetes/pki/apiserver.crt
        - --tls-private-key-file=/etc/kubernetes/pki/apiserver.key
      volumeMounts:
        - name: pki
          mountPath: /etc/kubernetes/pki
          readOnly: true
  volumes:
    - name: pki
      hostPath:
        path: /etc/kubernetes/pki
        type: DirectoryOrCreate
EOF
