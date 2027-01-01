#!/bin/bash
# The tests pass without Docker

. "$(dirname "$0")/tests.sh"
cmp -s "$project/main.tf" "$original/main.tf" || fail "main.tf has changed"
grep -rqE '^[[:space:]]*mock_provider[[:space:]]+"?docker"?' --include='*.tftest.hcl' . || fail "The tests do not use a mock of the provider docker"
run_tests || fail "tofu test fails without a Docker server: $(grep -m1 Error .log)"
passed=$(grep -oE '[0-9]+ passed' .log | cut -d' ' -f1)
[ "${passed:-0}" -ge 1 ] || fail "There are no tests"
