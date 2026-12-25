#!/bin/bash
# Question 5: Give a Pod a token that expires

kubectl create namespace tokens
kubectl create serviceaccount caller -n tokens
