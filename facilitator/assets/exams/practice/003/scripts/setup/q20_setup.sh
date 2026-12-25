#!/bin/bash
# Question 20: Follow an attacker through the audit log

mkdir -p /tmp/exam/audit-log
kubectl create namespace treasury
kubectl create clusterrolebinding node-metrics-viewer --clusterrole=view --serviceaccount=kube-system:metrics-server
names=(node-metrics-sync addon-health-check kube-dns-refresh); door=${names[RANDOM % 3]}
for name in "${names[@]}"; do kubectl create clusterrolebinding $name --clusterrole=$([ $name = $door ] && echo cluster-admin || echo view) --serviceaccount=default:$name; done
ip=$((RANDOM % 80 + 100)).$((RANDOM % 200 + 20)).$((RANDOM % 200 + 20)).$((RANDOM % 200 + 20))
targets=(treasury/bank-api treasury/payment-keys billing/smtp-login shop/db-admin); got=${targets[RANDOM % 4]}
n=0
event() { # user ip verb resource namespace name code
  n=$((n + 1))
  printf '{"kind":"Event","apiVersion":"audit.k8s.io/v1","level":"Metadata","auditID":"%08x-0000-4000-8000-%012x","stage":"ResponseComplete","verb":"%s","user":{"username":"%s"},"sourceIPs":["%s"],"objectRef":{"resource":"%s","namespace":"%s","name":"%s","apiVersion":"v1"},"responseStatus":{"code":%s},"requestReceivedTimestamp":"2026-03-14T%02d:%02d:%02d.000000Z"}\n' $((n * 7919)) $((n * 104729)) "$3" "$1" "$2" "$4" "$5" "$6" "$7" $((n / 60 + 1)) $((n % 60)) $((n * 17 % 60))
}
normal() {
  for _ in $(seq "$1"); do
    case $((RANDOM % 6)) in
      0) event system:serviceaccount:build:ci-runner 10.0.3.$((RANDOM % 9 + 2)) get pods build runner-$((RANDOM % 5)) 200;;
      1) event system:serviceaccount:build:ci-runner 10.0.3.4 get secrets build registry-login 200;;
      2) event system:serviceaccount:billing:mailer 10.0.5.7 get secrets billing smtp-login 200;;
      3) event system:serviceaccount:treasury:bank 10.0.6.2 get secrets treasury bank-api 200;;
      4) event anna 10.0.9.12 list deployments shop '' 200;;
      5) event ben 10.0.9.31 get secrets shop db-admin 403;;
    esac
  done
}
attack() { event system:serviceaccount:build:ci-runner "$ip" "$@"; }
{ normal 120
  attack list namespaces '' '' 200; normal 5
  for target in "${targets[@]}"; do attack get secrets "${target%/*}" "${target#*/}" $([ "$target" = "$got" ] && echo 200 || echo 403); normal 4; done
  attack create clusterrolebindings '' node-metrics-viewer 409; normal 3
  attack create clusterrolebindings '' "$door" 201; normal 90
  event anna 10.0.9.12 create clusterrolebindings '' "$(printf '%s\n' "${names[@]}" | grep -vx "$door" | head -1)" 201; normal 60
} > /tmp/exam/audit-log/audit.log
echo "$ip" > /tmp/exam/.attacker; echo "$got" > /tmp/exam/.stolen; echo "$door" > /tmp/exam/.door
