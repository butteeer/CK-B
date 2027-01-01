#!/bin/bash
# The short names too

page=$(ip netns exec office curl -s --max-time 5 http://intranet)
[[ "$page" == intranet* ]] || { echo "The intranet does not open by its short name"; exit 1; }
[ "$(ip netns exec office getent ahostsv4 printer | awk 'NR == 1 {print $1}')" = 10.50.0.90 ] || { echo "Other short names are not found"; exit 1; }
