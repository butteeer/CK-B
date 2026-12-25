#!/bin/bash
# Docker accepts the file, and the other settings are the same

jq -e '.icc == false and ."data-root" == "/var/lib/docker" and ."max-concurrent-downloads" == 5' /tmp/exam/engine/daemon.json || exit 1
dockerd --validate --config-file=/tmp/exam/engine/daemon.json 2>&1 | grep -q 'configuration OK'
