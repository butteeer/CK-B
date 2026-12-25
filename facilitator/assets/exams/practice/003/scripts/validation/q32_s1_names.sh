#!/bin/bash
# The affected Deployments are named

[ -s /tmp/exam/.affected ] && [ "$(sed 's#.*/##; s/[[:space:]]*$//; /^$/d' /tmp/exam/trivy/affected.txt | sort)" = "$(cat /tmp/exam/.affected)" ]
