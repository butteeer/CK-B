#!/bin/bash
# The tests find every one of these mistakes

. "$(dirname "$0")/tests.sh"
run_tests && grep -qE '[1-9][0-9]* passed' .log || fail "There are no tests that pass"
mistake() {
  sed "$2" "$original/main.tf" > main.tf
  cmp -s main.tf "$original/main.tf" && fail "ERROR: the mistake was not made: $1"
  run_tests && fail "The tests do not notice: $1"
}
mistake "wrong memory in prod" 's/512 : 128/256 : 128/'
mistake "wrong memory in dev" 's/512 : 128/512 : 512/'
mistake "wrong restart policy in prod" 's/"always" : "no"/"no" : "no"/'
mistake "wrong restart policy in dev" 's/"always" : "no"/"always" : "always"/'
mistake "wrong name" 's/"web-${var.environment}"/"web"/'
mistake "all environments are accepted" 's/condition     = .*/condition     = var.environment != null/'
exit 0
