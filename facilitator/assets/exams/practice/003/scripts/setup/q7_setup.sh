#!/bin/bash
# Question 7: Make a web server read-only

kubectl create namespace static
kubectl create deployment pages -n static --image=nginx:1.27-alpine
