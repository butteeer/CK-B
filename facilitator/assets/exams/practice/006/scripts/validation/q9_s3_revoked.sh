#!/bin/bash
# The revoked certificate does not work any more

. "$(dirname "$0")/clients.sh"
[ "$(page /admin/ /tmp/exam/pki/anna.crt /tmp/exam/pki/anna.key)" = administration ] || { echo "anna does not get in"; exit 1; }
page /admin/ /tmp/exam/pki/boris.crt /tmp/exam/pki/boris.key | grep -q administration && { echo "The revoked certificate of boris is accepted"; exit 1; }
exit 0
