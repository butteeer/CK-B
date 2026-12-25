#!/bin/bash
# Question 57: Let a script sign in as a ServiceAccount

mkdir -p /tmp/exam/robot
kubectl create namespace reporting
kubectl create serviceaccount report-bot -n reporting
kubectl create role read-settings -n reporting --verb=get,list --resource=configmaps
kubectl create rolebinding report-bot-settings -n reporting --role=read-settings --serviceaccount=reporting:report-bot
kubectl create configmap report-settings -n reporting --from-literal=format=pdf --from-literal=language=en
