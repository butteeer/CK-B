#!/bin/bash
# The website works, each time

. "$(dirname "$0")/company.sh"
for _ in 1 2 3; do [ "$(page)" = 'Welcome to the shop' ] || fail "The website answers: $(page | grep -i title)"; done
