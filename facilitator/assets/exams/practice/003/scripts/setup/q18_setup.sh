#!/bin/bash
# Question 18: Let a service decide which images may run

mkdir -p /tmp/exam/image-policy && cd /tmp/exam/image-policy
cat > backend.yaml <<'EOF'
apiVersion: v1
kind: Config
clusters:
  - name: image-check
    cluster:
      certificate-authority: /etc/kubernetes/image-policy/backend-ca.crt
      server: ""
users:
  - name: api-server
    user:
      client-certificate: /etc/kubernetes/pki/apiserver-client.crt
      client-key: /etc/kubernetes/pki/apiserver-client.key
contexts:
  - name: image-check
    context:
      cluster: image-check
      user: api-server
current-context: image-check
EOF
cat > admission.yaml <<'EOF'
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
  - name: ImagePolicyWebhook
    configuration:
      imagePolicy:
        kubeConfigFile: ""
        allowTTL: 50
        denyTTL: 50
        retryBackoff: 500
        defaultAllow: true
EOF
cat > kube-apiserver.yaml <<'EOF'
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
        - --authorization-mode=Node,RBAC
        - --enable-admission-plugins=NodeRestriction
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
