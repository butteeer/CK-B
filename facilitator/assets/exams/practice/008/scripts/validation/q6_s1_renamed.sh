#!/bin/bash
# The new names are in the state, and the key is the same

. "$(dirname "$0")/project.sh"
. "$(dirname "$0")/addresses.sh"
cmp -s shop.conf "$original/shop.conf" || fail "shop.conf has changed"
plan_json
same_resources || exit 1
tofu state list 2> /dev/null | sort | tr '\n' ' ' | grep -qx 'module.shop_config.local_file.this random_id.api_key ' || fail "The state still has the old names"
