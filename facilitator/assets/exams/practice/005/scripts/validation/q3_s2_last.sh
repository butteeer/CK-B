#!/bin/bash
# The last page and its header

answers=$(tr -d '\r ' < /tmp/exam/http.txt)
grep -qxE 'address=http://127\.0\.0\.1:8088/shop/en/?' <<< "$answers" || { echo "The last address is wrong"; exit 1; }
grep -qx 'release=2026.12.4' <<< "$answers" || { echo "The release is wrong"; exit 1; }
