#!/bin/bash
# accepted PORT ENVIRONMENT, refused PORT ENVIRONMENT MESSAGE

. "$(dirname "$0")/project.sh"
init
try() { tofu plan -no-color -var "port=$1" -var "environment=$2" > "$work/.log" 2>&1; }
accepted() { try "$1" "$2" || fail "port $1 and environment $2 are refused"; }
refused() {
  try "$1" "$2" && fail "port $1 and environment $2 are accepted"
  tr -d '\n│' < "$work/.log" | tr -s ' ' | grep -qF "$3" || fail "The message is missing for port $1 and environment $2"
}
