#!/bin/bash
# The headers of a normal page

. "$(dirname "$0")/headers.sh"
headers / | head -1 | grep -q 200 || { echo "The website does not work"; exit 1; }
expect / strict-transport-security 'max-age=31536000(; *includesubdomains)?(; *preload)?'
expect / x-content-type-options nosniff
expect / x-frame-options deny
expect / content-security-policy "default-src 'self';?"
