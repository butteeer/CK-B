#!/bin/bash
# The report has all its lines

report=$(python3 "$(dirname "$0")/cron.py") || exit 1
expected="Stock on $(date -u +%F)
paper 120
pens 48
End of report"
[ "$report" = "$expected" ] || { echo "The report is not complete: $report"; exit 1; }
