#!/bin/bash
# The chart can be rendered with every value

(cd /tmp/exam/helm/reports && md5sum -c --status /tmp/exam/.reports-values) || exit 1
helm lint /tmp/exam/helm/reports > /dev/null || exit 1
rendered=$(helm template check /tmp/exam/helm/reports) || exit 1
grep -q 'image: "\?nginx:1.27-alpine"\?' <<< "$rendered"
