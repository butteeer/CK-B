#!/bin/bash
# The shop answers under its new name

kubectl exec probe -n dns-alias -- wget -T 10 -qO- http://shop.internal 2> /dev/null | grep -qi nginx
