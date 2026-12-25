#!/bin/bash
# The profile denies writing and has the right name

rules=$(grep -vE '^[[:space:]]*#' /tmp/exam/apparmor/scanner-readonly) || exit 1
grep -qE '^[[:space:]]*(profile[[:space:]]+)?"?scanner-readonly"?[[:space:]].*\{' <<< "$rules" || exit 1
grep -qE '^[[:space:]]*(audit[[:space:]]+)?deny[[:space:]]+(file[[:space:]]+)?/\*\*[[:space:]]+[wakl]*w[wakl]*[[:space:]]*,' <<< "$rules" && grep -qE '^[[:space:]]*file,' <<< "$rules"
