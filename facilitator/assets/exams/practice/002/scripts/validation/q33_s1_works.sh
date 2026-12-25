#!/bin/bash
# The file gives access to the cluster

[ "$(kubectl --kubeconfig=/tmp/exam/kubeconfig/ops.yaml get nodes -o name | wc -l)" = 3 ]
