#!/bin/bash
# Containers are separated and cannot get more privileges

jq -e '.icc == false and ."no-new-privileges" == true' /tmp/exam/engine/daemon.json
