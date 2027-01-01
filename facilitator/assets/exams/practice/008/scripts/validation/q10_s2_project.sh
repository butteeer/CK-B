#!/bin/bash
# The project uses it, and nothing is left in the folder

. "$(dirname "$0")/project.sh"
name=$(cat "$original/shop.txt")
[ "$(cat shop.txt)" = "$name" ] || fail "shop.txt has changed"
left=$(find . -path ./.terraform -prune -o -name '*.tfstate*' -size +0 -print | head -1)
[ -z "$left" ] || fail "There is still a local state: $left"
rm -rf "$work/.terraform"
export KUBECONFIG=/dev/null
init
unset KUBECONFIG
tofu state list 2> /dev/null | grep -q random_pet.shop || fail "The project does not find the state"
clean_plan
