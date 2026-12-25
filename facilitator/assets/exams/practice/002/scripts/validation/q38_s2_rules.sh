#!/bin/bash
# Wrong values are refused

try() { kubectl create --dry-run=server -f - > /dev/null 2>&1 <<EOF
{"apiVersion": "farm.example/v1", "kind": "Greenhouse", "metadata": {"name": "check", "namespace": "farm"}, "spec": $1}
EOF
}
try '{"crop": "pepper", "temperature": 10}' && try '{"crop": "cucumber", "temperature": 35}' || exit 1
for wrong in '{"temperature": 20}' '{"crop": "banana"}' '{"crop": "tomato", "temperature": 9}' '{"crop": "tomato", "temperature": 36}' '{"crop": "tomato", "temperature": 20.5}'; do try "$wrong" && exit 1; done
exit 0
