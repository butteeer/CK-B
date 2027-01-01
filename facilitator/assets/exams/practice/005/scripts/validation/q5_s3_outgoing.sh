#!/bin/bash
# The internal server reaches the internet with the address of the gateway

page=$(ip netns exec web curl -s --max-time 3 http://203.0.113.10)
[[ "$page" == "internet"*client=203.0.113.1 ]] || { echo "web does not reach the internet: $page"; exit 1; }
