#!/bin/bash
# Requests stay on the node where they arrive

[ "$(kubectl get service kiosk -n kiosk -o jsonpath='{.spec.externalTrafficPolicy}')" = Local ]
