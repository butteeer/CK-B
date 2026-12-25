#!/bin/bash
# Containers survive a restart, and their logs stay small

jq -e '."live-restore" == true and ."log-driver" == "json-file" and ."log-opts"."max-size" == "10m" and ."log-opts"."max-file" == "3"' /tmp/exam/engine/daemon.json
