#!/bin/bash
# The website sees the real address of the visitor

page=$(ip netns exec internet curl -s --max-time 3 http://203.0.113.1:8080)
[[ "$page" == *client=203.0.113.10 ]] || { echo "The website sees: $page"; exit 1; }
