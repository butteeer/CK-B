#!/bin/bash
# The two manifests without a valid signature are named

genuine=$(cat /tmp/exam/.genuine) || exit 1
expected=$(printf 'notes-%s.yaml\n' v1.4.0 v1.4.1 v1.4.2 | grep -vxF "notes-$genuine.yaml")
[ "$(sed 's#.*/##; s/[[:space:]]*$//; /^$/d' /tmp/exam/release/rejected.txt | sort)" = "$expected" ]
