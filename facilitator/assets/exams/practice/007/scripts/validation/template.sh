#!/bin/bash
# expect SERVER LINES: the settings of a server, without comments and spaces

. "$(dirname "$0")/project.sh"
expect() {
  local found
  found=$(docker exec "$1" cat /etc/shop/shop.conf 2> /dev/null | tr -d ' \t\r' | grep -vE '^(#|$)' | sort)
  [ "$found" = "$(tr ' ' '\n' <<< "$2" | sort)" ] || { echo "$1 has the settings:"; echo "$found"; exit 1; }
}
