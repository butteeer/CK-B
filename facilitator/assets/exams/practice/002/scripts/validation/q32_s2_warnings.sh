#!/bin/bash
# All warnings are saved

expected=$(kubectl logs exporter -n exports -c app | grep WARN); [ -n "$expected" ] || exit 1
[ "$(cat /tmp/exam/exports/warnings.txt)" = "$expected" ]
