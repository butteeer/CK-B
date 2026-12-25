#!/bin/bash
# The root file system is read-only

[ "$(kubectl get deployment pages -n static -o jsonpath='{.spec.template.spec.containers[0].securityContext.readOnlyRootFilesystem}')" = "true" ]
