#!/bin/bash
# The new report is saved

jq -e --arg pod "Pod/$(cat /tmp/exam/.critical)" '.[0] | (.object | startswith($pod)) and .score >= 0 and (.scoring.critical // []) == []' /tmp/exam/kubesec/report.json
