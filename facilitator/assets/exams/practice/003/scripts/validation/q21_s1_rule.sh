#!/bin/bash
# The name of the rule is correct

[ "$(sed 's/^[[:space:]"]*//; s/[[:space:]"]*$//' /tmp/exam/falco/rule.txt)" = "Sensitive file opened by an unknown program" ]
