#!/bin/bash
# The version of nginx is hidden, in the header and on error pages

. "$(dirname "$0")/headers.sh"
headers / | head -1 | grep -q 200 || { echo "The website does not work"; exit 1; }
if { headers /; curl -sk --max-time 5 "https://$address/missing"; } | grep -qiE 'nginx/[0-9]'; then echo "The version is still visible"; exit 1; fi
exit 0
