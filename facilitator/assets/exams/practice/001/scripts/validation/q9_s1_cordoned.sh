#!/bin/bash
# The node no longer accepts Pods

[ "$(kubectl get nodes -l maintenance=planned -o jsonpath='{.items[*].spec.unschedulable}')" = "true" ]
