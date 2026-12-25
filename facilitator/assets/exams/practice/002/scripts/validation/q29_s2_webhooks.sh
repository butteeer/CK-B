#!/bin/bash
# Only the leftover check is gone

[ "$(kubectl get validatingwebhookconfigurations -o jsonpath='{.items[*].metadata.name}')" = "billing-labels" ]
