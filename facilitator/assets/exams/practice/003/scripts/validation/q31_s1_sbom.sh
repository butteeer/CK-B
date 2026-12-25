#!/bin/bash
# The SBOM of the affected image is saved

jq -e '(.spdxVersion | startswith("SPDX-")) and any(.packages[]; .name == "libxml2") and any(.packages[]; .name == "nginx") and (.packages | length) > 20' /tmp/exam/sbom/affected.json
