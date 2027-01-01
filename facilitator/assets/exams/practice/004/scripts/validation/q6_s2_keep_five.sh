#!/bin/bash
# Five old files, all compressed, and small logs stay

result=$("$(dirname "$0")/rotate.sh") || { echo "$result"; exit 1; }
for line in old=5 compressed=5 small=kept; do
  grep -qx "$line" <<< "$result" || { echo "Expected $line, found: $result"; exit 1; }
done
