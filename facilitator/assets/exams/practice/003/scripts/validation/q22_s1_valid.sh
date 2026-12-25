#!/bin/bash
# Falco accepts the file

grep -q 'Package manager in container' /tmp/exam/falco/rules.yaml || exit 1
docker run --rm -v /tmp/exam/falco:/rules --entrypoint falco falcosecurity/falco:0.41.3 -V /rules/rules.yaml 2> /dev/null | grep -q 'rules.yaml: Ok'
