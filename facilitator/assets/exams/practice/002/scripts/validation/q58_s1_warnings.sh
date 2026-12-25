#!/bin/bash
# The script shows only warnings

kubectl create -f /tmp/exam/.events.json > /dev/null 2>&1 # in case they have expired
output=$(bash /tmp/exam/events/warnings.sh) || exit 1
for reason in FailedMount BackOff Unhealthy FailedScheduling; do grep -q $reason <<< "$output" || exit 1; done
! grep -qE 'loader-7b44|Started container|already present' <<< "$output"
