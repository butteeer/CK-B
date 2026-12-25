#!/bin/bash
# The reason is found

[ "$(tr -d '[:space:]' < /tmp/exam/importer/reason.txt)" = "OOMKilled" ]
