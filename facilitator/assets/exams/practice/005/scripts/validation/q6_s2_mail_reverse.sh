#!/bin/bash
# Mail server and reverse lookup

ask() { ip netns exec client dig +short +time=2 +tries=1 @10.60.0.53 "$@"; }
[ "$(ask lab.example MX)" = '10 mail.lab.example.' ] || { echo "The mail server is wrong"; exit 1; }
[ "$(ask mail.lab.example A)" = 10.60.0.25 ] || { echo "mail.lab.example is wrong"; exit 1; }
[ "$(ask -x 10.60.0.80)" = web.lab.example. ] || { echo "10.60.0.80 does not lead to web.lab.example"; exit 1; }
