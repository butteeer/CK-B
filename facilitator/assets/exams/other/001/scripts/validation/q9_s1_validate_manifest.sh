#!/bin/bash
# Validate script for Question 9, Step 1: Check if the file holds the manifest of nginx:1.21.0

file=/tmp/exam/q9/manifest.json
if [ ! -s "$file" ] || ! jq empty "$file" 2> /dev/null; then
  echo "❌ There is no valid manifest at $file"
  exit 1
fi

# The manifest does not contain the name of the image, so compare it with the one in the registry
digests=$(docker manifest inspect nginx:1.21.0 | jq -r '.manifests[].digest')
if [ -z "$digests" ]; then
  echo "❌ The manifest could not be read from the registry"
  exit 1
fi

for digest in $digests; do
  if ! grep -q "$digest" "$file"; then
    echo "❌ The file is not the manifest of nginx:1.21.0"
    exit 1
  fi
done

echo "✅ The file holds the manifest of nginx:1.21.0"
exit 0
