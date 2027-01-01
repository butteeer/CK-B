#!/bin/bash
# Both workspaces have been applied

. "$(dirname "$0")/project.sh"
list() { (cd "$1" 2> /dev/null && grep -H . ./*) | tr '\n' ' '; }
[ "$(list servers/dev)" = './server-1.conf:size=small ' ] || fail "servers/dev: $(list servers/dev)"
[ "$(list servers/prod)" = './server-1.conf:size=large ./server-2.conf:size=large ./server-3.conf:size=large ' ] || fail "servers/prod: $(list servers/prod)"
for workspace in dev prod; do
  tofu workspace list 2> /dev/null | tr -d '* ' | grep -qx $workspace || fail "The workspace $workspace does not exist"
  export TF_WORKSPACE=$workspace
  clean_plan
  unset TF_WORKSPACE
done
count() { TF_WORKSPACE=$1 tofu state list 2> /dev/null | grep -c local_file; }
[ "$(count dev) $(count prod)" = '1 3' ] || fail "The states have $(count dev) and $(count prod) servers"
