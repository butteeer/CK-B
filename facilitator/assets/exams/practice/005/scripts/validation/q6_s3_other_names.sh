#!/bin/bash
# Foreign names are passed on, unknown names of the own zone are not

ask() { ip netns exec client dig +time=2 +tries=1 @10.60.0.53 "$@"; }
[ "$(ask +short www.outside.example A)" = 198.51.100.25 ] || { echo "Foreign names are not passed on"; exit 1; }
ask nothing.lab.example A | grep -q 'status: NXDOMAIN' || { echo "nothing.lab.example should not exist"; exit 1; }
