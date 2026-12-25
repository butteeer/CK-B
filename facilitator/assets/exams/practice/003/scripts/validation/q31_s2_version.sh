#!/bin/bash
# The version of the library is correct

version=$(jq -r 'first(.packages[] | select(.name == "libxml2") | .versionInfo)' /tmp/exam/sbom/affected.json); [ -n "$version" ] && [ "$version" != null ] || exit 1
[ "$(tr -d '[:space:]' < /tmp/exam/sbom/version.txt)" = "$version" ]
