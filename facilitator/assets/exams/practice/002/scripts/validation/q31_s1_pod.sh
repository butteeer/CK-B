#!/bin/bash
# The right Pod was found

grep -qE "^worker-$(cat /tmp/exam/.hungry-worker)-[a-z0-9]+-[a-z0-9]+$" <<< "$(sed 's#.*/##' /tmp/exam/workers/pod.txt | tr -d '[:space:]')"
