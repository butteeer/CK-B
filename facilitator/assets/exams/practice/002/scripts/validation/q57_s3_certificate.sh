#!/bin/bash
# The certificate of the cluster is part of the file

config=$(kubectl config view --raw --kubeconfig=/tmp/exam/robot/report-bot.yaml -o json) || exit 1
own=$(kubectl config view --raw --minify --flatten -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
[ -n "$own" ] || exit 1
jq -e --arg own "$own" '.clusters | length == 1 and (.[0].cluster | ."certificate-authority-data" == $own and ."insecure-skip-tls-verify" != true)' <<< "$config"
