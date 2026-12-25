#!/bin/bash
# The Secret has the password

[ "$(kubectl get secret smtp -n mailer -o jsonpath='{.data.password}' | base64 -d)" = "tidal-otter-91" ]
