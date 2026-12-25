#!/bin/bash
# The container only sees the file password

[ "$(kubectl exec deployment/sender -n mailing -- ls /etc/smtp 2> /dev/null)" = password ] || exit 1
[ "$(kubectl exec deployment/sender -n mailing -- cat /etc/smtp/password)" = "$(kubectl get secret smtp -n mailing -o jsonpath='{.data.password}' | base64 -d)" ]
