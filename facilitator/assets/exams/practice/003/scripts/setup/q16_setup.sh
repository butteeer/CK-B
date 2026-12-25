#!/bin/bash
# Question 16: Work through a CIS benchmark report

cd /tmp && mkdir -p exam/cis/node/etc/kubernetes/manifests exam/cis/node/var/lib/kubelet && cd exam/cis
manifest() {
  printf 'apiVersion: v1\nkind: Pod\nmetadata:\n  name: %s\n  namespace: kube-system\nspec:\n  hostNetwork: true\n  containers:\n    - name: %s\n      image: %s\n      command:\n        - %s\n' "$1" "$1" "$2" "$1"
  shift 2; printf '        - %s\n' "$@"
}
manifest etcd registry.k8s.io/etcd:3.5.16-0 --data-dir=/var/lib/etcd --listen-client-urls=https://127.0.0.1:2379 --cert-file=/etc/kubernetes/pki/etcd/server.crt --key-file=/etc/kubernetes/pki/etcd/server.key --client-cert-auth=false --auto-tls=true --trusted-ca-file=/etc/kubernetes/pki/etcd/ca.crt > node/etc/kubernetes/manifests/etcd.yaml
manifest kube-controller-manager registry.k8s.io/kube-controller-manager:v1.31.5 --bind-address=0.0.0.0 --kubeconfig=/etc/kubernetes/controller-manager.conf --use-service-account-credentials=true > node/etc/kubernetes/manifests/kube-controller-manager.yaml
manifest kube-scheduler registry.k8s.io/kube-scheduler:v1.31.5 --bind-address=127.0.0.1 --kubeconfig=/etc/kubernetes/scheduler.conf --profiling=true > node/etc/kubernetes/manifests/kube-scheduler.yaml
echo '# credentials of the administrator' > node/etc/kubernetes/admin.conf
echo '# configuration of the kubelet' > node/var/lib/kubelet/config.yaml
chmod 600 node/etc/kubernetes/manifests/*; chmod 644 node/etc/kubernetes/manifests/etcd.yaml node/etc/kubernetes/admin.conf; chmod 666 node/var/lib/kubelet/config.yaml
cat > report.txt <<'EOF'
[INFO] 1 Control Plane Security Configuration
[FAIL] 1.1.7  Ensure that the etcd pod specification file permissions are set to 600 or more restrictive
[PASS] 1.1.3  Ensure that the controller manager pod specification file permissions are set to 600 or more restrictive
[FAIL] 1.1.13 Ensure that the default administrative credential file permissions are set to 600
[FAIL] 1.3.2  Ensure that the --profiling argument of the controller manager is set to false
[FAIL] 1.3.7  Ensure that the --bind-address argument of the controller manager is set to 127.0.0.1
[FAIL] 1.4.1  Ensure that the --profiling argument of the scheduler is set to false
[INFO] 2 Etcd Node Configuration
[FAIL] 2.2    Ensure that the --client-cert-auth argument of etcd is set to true
[FAIL] 2.3    Ensure that the --auto-tls argument of etcd is not set to true
[WARN] 2.7    Ensure that a unique Certificate Authority is used for etcd
[INFO] 4 Worker Node Security Configuration
[FAIL] 4.1.9  If the kubelet config.yaml configuration file is being used, ensure its permissions are set to 600 or more restrictive

Files: /etc/kubernetes/manifests/etcd.yaml, /etc/kubernetes/manifests/kube-controller-manager.yaml,
       /etc/kubernetes/manifests/kube-scheduler.yaml, /etc/kubernetes/admin.conf, /var/lib/kubelet/config.yaml
EOF
