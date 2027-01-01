#!/bin/bash
# It has been applied

. "$(dirname "$0")/project.sh"
state_json
clean_plan
grep -qx 'name=flower' shop.conf 2> /dev/null && grep -qxE 'token=[0-9a-f]{8}' shop.conf || fail "shop.conf does not have the right lines"
[ "$(basename "$(tofu output -raw settings_file 2> /dev/null)")" = shop.conf ] || fail "The output settings_file is not right"
