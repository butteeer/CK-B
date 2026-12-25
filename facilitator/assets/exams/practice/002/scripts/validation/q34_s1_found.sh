#!/bin/bash
# The right certificate was found

[ "$(basename "$(tr -d '[:space:]' < /tmp/exam/pki/expires.txt)" .crt)" = "$(cat /tmp/exam/.expiring)" ]
