#!/bin/bash
# The code is correct

tr -d '[:space:]' < /tmp/exam/debug/code.txt | sed 's/$/\n/' | sha256sum -c --status <(sed 's/ .*/  -/' /tmp/exam/.session-code)
