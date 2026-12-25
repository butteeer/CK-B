#!/bin/bash
# Question 3: Run untrusted code in a sandbox

kubectl create namespace sandbox
kubectl create deployment untrusted -n sandbox --image=nginx:1.27-alpine
