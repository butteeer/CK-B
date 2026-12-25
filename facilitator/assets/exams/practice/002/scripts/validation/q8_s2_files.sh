#!/bin/bash
# Both files have the right content

[ "$(kubectl exec reader -n combined -- cat /etc/app/mode)" = "production" ] || exit 1
[ "$(kubectl exec reader -n combined -- cat /etc/app/login/password)" = "blue-heron-42" ]
