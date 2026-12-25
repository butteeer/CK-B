#!/bin/bash
# The file has the mode 0440

[ "$(kubectl exec deployment/sender -n mailing -- stat -L -c '%a %g' /etc/smtp/password 2> /dev/null)" = "440 10001" ]
