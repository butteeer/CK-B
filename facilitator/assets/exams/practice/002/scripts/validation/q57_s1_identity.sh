#!/bin/bash
# The file signs in as report-bot and nobody else

file=/tmp/exam/robot/report-bot.yaml
[ -s $file ] || exit 1
[ "$(kubectl --kubeconfig=$file auth whoami -o jsonpath='{.status.userInfo.username}')" = system:serviceaccount:reporting:report-bot ] || exit 1
config=$(kubectl config view --raw --kubeconfig=$file -o json) || exit 1
jq -e '(.users | length) == 1 and (.users[0].user | has("client-key-data") or has("client-certificate-data") or has("client-key") | not)' <<< "$config"
