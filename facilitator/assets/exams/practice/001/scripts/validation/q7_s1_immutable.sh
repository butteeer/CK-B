#!/bin/bash
# Secret api-key is immutable and still has its content

object=$(kubectl get secret api-key -n payments -o json) || exit 1
jq -e '.immutable == true and (.data.key | @base64d) == "k3y-7741"' <<< "$object"
