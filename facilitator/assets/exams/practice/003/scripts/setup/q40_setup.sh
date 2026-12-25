#!/bin/bash
# Question 40: Decide who gets a certificate

mkdir -p /tmp/exam/requests
kubectl create clusterrolebinding night-shift --clusterrole=cluster-admin --group=night-shift
kubectl create clusterrolebinding developers --clusterrole=view --group=developers
kubectl create clusterrolebinding testers --clusterrole=view --group=testers
people=(noah lea); bad=${people[RANDOM % 2]}
for person in $(printf '%s\n' mia noah lea | shuf); do
  group=testers; [ $person = mia ] && group=developers
  subject="/CN=$person/O=$group"; [ $person = $bad ] && subject="$subject/O=night-shift"
  name=access-$(openssl rand -hex 3)
  request=$(openssl req -new -newkey rsa:2048 -nodes -keyout /dev/null -subj "$subject" 2> /dev/null | base64 -w0)
  kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata: {name: $name}
spec: {request: $request, signerName: kubernetes.io/kube-apiserver-client, usages: [client auth]}
EOF
  echo "$name" > /tmp/exam/.request-$person
done
echo "$bad" > /tmp/exam/.denied-person
