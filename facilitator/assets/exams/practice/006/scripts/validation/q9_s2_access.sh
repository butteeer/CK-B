#!/bin/bash
# anna gets in. Others only see the public page.

. "$(dirname "$0")/clients.sh"
[ "$(page /admin/ /tmp/exam/pki/anna.crt /tmp/exam/pki/anna.key)" = administration ] || { echo "anna does not get in"; exit 1; }
[ "$(page /)" = 'public page' ] || { echo "The public page is not open for everybody"; exit 1; }
page /admin/ | grep -q administration && { echo "/admin/ is open without a certificate"; exit 1; }
page /admin/ /opt/practice/foreign.crt /opt/practice/foreign.key | grep -q administration && { echo "A certificate of somebody else is accepted"; exit 1; }
exit 0
