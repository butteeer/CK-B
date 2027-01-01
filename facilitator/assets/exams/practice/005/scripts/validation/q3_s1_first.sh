#!/bin/bash
# The first answer, without following it

grep -qx 'status=301' <(tr -d '\r ' < /tmp/exam/http.txt) || { echo "The first status code is wrong"; exit 1; }
