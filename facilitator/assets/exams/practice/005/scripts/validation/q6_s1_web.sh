#!/bin/bash
# Address and second name

ask() { ip netns exec client dig +short +time=2 +tries=1 @10.60.0.53 "$@"; }
[ "$(ask web.lab.example A)" = 10.60.0.80 ] || { echo "web.lab.example is wrong"; exit 1; }
[ "$(ask www.lab.example CNAME)" = web.lab.example. ] || { echo "www.lab.example is not an alias"; exit 1; }
[ "$(ask www.lab.example A | tail -1)" = 10.60.0.80 ] || { echo "www.lab.example does not lead to the address"; exit 1; }
