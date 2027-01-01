#!/bin/bash
# Maximum age and warning time in /etc/shadow

IFS=: read -r _ _ _ _ max warn _ < <(docker exec server01 getent shadow deploy)
[ "$max" = 90 ] && [ "$warn" = 14 ] || { echo "Maximum age: '$max', warning: '$warn'"; exit 1; }
