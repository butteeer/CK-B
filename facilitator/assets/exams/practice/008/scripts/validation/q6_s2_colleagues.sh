#!/bin/bash
# It works with the state of a colleague too

. "$(dirname "$0")/project.sh"
. "$(dirname "$0")/addresses.sh"
cp -a "$original/terraform.tfstate" "$original/shop.conf" .
init
plan_json
same_resources || { echo "This is the plan of a colleague who still has the old state"; exit 1; }
