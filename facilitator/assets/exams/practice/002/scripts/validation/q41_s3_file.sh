#!/bin/bash
# The file can be applied to this cluster

[ "$(kubectl apply --dry-run=server -f /tmp/exam/manifests/intranet.yaml -o name 2> /dev/null | wc -l)" = 3 ]
