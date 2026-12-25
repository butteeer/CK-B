#!/bin/bash
# The file has the password and mode 0400

kubectl rollout status deployment mailer -n mailer --timeout=20s > /dev/null || exit 1
[ "$(kubectl exec deployment/mailer -n mailer -- sh -c 'cat /etc/smtp/password; echo; stat -L -c %a /etc/smtp/password')" = "$(printf 'tidal-otter-91\n400')" ]
