#!/bin/bash
# Pods do not get a token of default automatically

[ "$(kubectl get serviceaccount default -n deploy-bot -o jsonpath='{.automountServiceAccountToken}')" = false ]
