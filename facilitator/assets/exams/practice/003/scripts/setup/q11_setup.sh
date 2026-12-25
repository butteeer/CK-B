#!/bin/bash
# Question 11: Allow access to a single Secret

kubectl create namespace apps
kubectl create serviceaccount web -n apps
for name in web-tls root-password; do kubectl create secret generic $name -n apps --from-literal=value=$name; done
