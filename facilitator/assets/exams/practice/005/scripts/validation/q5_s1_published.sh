#!/bin/bash
# The website answers on the address of the gateway

page=$(ip netns exec internet curl -s --max-time 3 http://203.0.113.1:8080)
[[ "$page" == "web port=80"* ]] || { echo "No answer on 203.0.113.1:8080"; exit 1; }
