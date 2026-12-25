#!/bin/bash
# The message of the crash is saved

expected=$(kubectl logs exporter -n exports -c uploader --previous | tail -1); [ -n "$expected" ] || exit 1
[ "$(cat /tmp/exam/exports/crash.txt)" = "$expected" ]
