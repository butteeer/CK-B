#!/bin/bash
# The release was rolled back and upgraded with Helm

history=$(helm history webshop -n webshop -o json) || exit 1
jq -e 'any(.[]; .description | test("^Rollback to 1")) and .[-1].status == "deployed" and (.[-1].description | test("^Upgrade"))' <<< "$history"
