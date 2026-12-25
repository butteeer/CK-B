#!/bin/bash
# The file with a negative score is named

[ "$(basename "$(tr -d '[:space:]' < /tmp/exam/kubesec/critical.txt)" .yaml)" = "$(cat /tmp/exam/.critical)" ]
