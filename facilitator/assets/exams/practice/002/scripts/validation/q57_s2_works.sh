#!/bin/bash
# ConfigMaps can be read without naming the namespace

kubectl --kubeconfig=/tmp/exam/robot/report-bot.yaml get configmaps -o name | grep -qx configmap/report-settings
