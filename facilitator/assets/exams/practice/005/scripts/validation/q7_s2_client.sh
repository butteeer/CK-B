#!/bin/bash
# The servers get the address of the client

answer=$(curl -s --max-time 5 http://10.71.0.10/)
[[ "$answer" =~ ^web[12]\ client=10\.71\.0\.1$ ]] || { echo "The answer is: $answer"; exit 1; }
