#!/bin/bash
# The address of the attacker is correct

[ "$(tr -d '[:space:]"' < /tmp/exam/audit-log/ip.txt)" = "$(cat /tmp/exam/.attacker)" ]
