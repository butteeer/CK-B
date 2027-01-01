#!/bin/bash
# Wrong values are refused before anything is changed

. "$(dirname "$0")/role.sh"
use_role 'website_name: Flower shop'
[ $status = 0 ] || { echo "The role does not work with the right values"; exit 1; }
refuse() {
  local variable=$1
  shift
  use_role "$@"
  [ $status != 0 ] || { echo "The role accepts: $*"; exit 1; }
  grep -E 'fatal|msg|FAILED|ERROR' "$log" | grep -q "$variable" || { echo "The message does not name $variable, for: $*"; exit 1; }
  grep -qE 'changed=[1-9]' "$log" && { echo "Something was changed before the error, for: $*"; exit 1; }
}
refuse website_name 'website_port: 8080'
refuse website_port 'website_name: x' 'website_port: 80'
refuse website_port 'website_name: x' 'website_port: 70000'
refuse website_port 'website_name: x' 'website_port: many'
refuse website_env 'website_name: x' 'website_env: testing'
exit 0
