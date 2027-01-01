#!/bin/bash
# Every server gets the right value

. "$(dirname "$0")/project.sh"
rm -f /tmp/exam/limits/*.conf
play_ok site.yml
for pair in web1=500 web2=200 test1=100; do
  [ "$(cat "/tmp/exam/limits/${pair%=*}.conf")" = "max_clients=${pair#*=}" ] || { echo "${pair%=*}: $(cat "/tmp/exam/limits/${pair%=*}.conf")"; exit 1; }
done
