#!/bin/bash
# The same headers on other answers

. "$(dirname "$0")/headers.sh"
headers /api/ | head -1 | grep -q 200 || { echo "/api/ does not work"; exit 1; }
headers /missing | head -1 | grep -q 404 || { echo "/missing should give the status 404"; exit 1; }
for path in /api/ /missing; do
  expect $path strict-transport-security 'max-age=31536000(; *includesubdomains)?(; *preload)?'
  expect $path x-content-type-options nosniff
  expect $path x-frame-options deny
  expect $path content-security-policy "default-src 'self';?"
done
expect /api/ cache-control no-store
