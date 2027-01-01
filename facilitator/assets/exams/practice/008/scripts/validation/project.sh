#!/bin/bash
# The checks work in a copy of the project, so they never change the original

unset "${!TF_VAR_@}" TF_WORKSPACE TF_CLI_ARGS
export TF_CLI_CONFIG_FILE=/home/candidate/.tofurc TF_IN_AUTOMATION=1 TF_INPUT=0
project=/tmp/exam/terraform
original=/opt/practice/terraform
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -a "$project/." "$work/" && cd "$work" || exit 1

fail() { echo "$*"; exit 1; }
init() { tofu init -no-color > "$work/.log" 2>&1 || fail "tofu init fails: $(grep -m1 Error "$work/.log")"; }

# No changes are left to do
clean_plan() {
  tofu plan -no-color -detailed-exitcode "$@" > "$work/.log" 2>&1
  case $? in
    0) ;;
    2) fail "tofu plan still wants to change something: $(grep -m1 -E '^Plan:|^Changes to Outputs' "$work/.log")" ;;
    *) fail "tofu plan fails: $(grep -m1 Error "$work/.log")" ;;
  esac
}

# plan_json OPTIONS...: the plan as JSON, in plan.json
plan_json() {
  tofu plan -no-color -out="$work/.plan" "$@" > "$work/.log" 2>&1 && tofu show -json "$work/.plan" > "$work/plan.json" 2>> "$work/.log" || fail "tofu plan fails: $(grep -m1 Error "$work/.log")"
}

# The state as JSON, in state.json
state_json() { tofu show -json > "$work/state.json" 2> "$work/.log" && [ -s "$work/state.json" ] || fail "There is no state"; }
