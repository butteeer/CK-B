#!/bin/bash
# Docker only uses encrypted connections to registries

jq -e '(."insecure-registries" // []) == []' /tmp/exam/engine/daemon.json
