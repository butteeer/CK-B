#!/bin/bash
# Question 6: Take away permissions that are not needed

kubectl create namespace ci
kubectl create serviceaccount ci-bot -n ci
kubectl create role ci-role -n ci --verb='*' --resource=pods,secrets,configmaps
kubectl create rolebinding ci-binding -n ci --role=ci-role --serviceaccount=ci:ci-bot
