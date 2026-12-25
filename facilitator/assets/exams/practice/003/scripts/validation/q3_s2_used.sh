#!/bin/bash
# The Deployment uses the RuntimeClass

[ "$(kubectl get deployment untrusted -n sandbox -o jsonpath='{.spec.template.spec.runtimeClassName}')" = "gvisor" ]
