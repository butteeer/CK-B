#!/bin/bash
# Plain Secrets can be read, and only Secrets are affected

config=$(kubectl annotate --local -f /tmp/exam/encryption/config.yaml -o json checked=yes) || exit 1
jq -e '(.resources | length) == 1 and .resources[0].resources == ["secrets"] and (.resources[0].providers | length) > 1 and .resources[0].providers[-1] == {"identity": {}}' <<< "$config"
