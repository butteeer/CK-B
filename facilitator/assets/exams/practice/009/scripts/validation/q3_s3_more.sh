#!/bin/bash
# A third server needs no change in the code

. "$(dirname "$0")/cloud.sh"
pages 2
trap 'tofu apply -auto-approve > /dev/null 2>&1; rm -f "$log"' EXIT
apply -var servers=3
sleep 1
play
pages 3
apply
play
pages 2
