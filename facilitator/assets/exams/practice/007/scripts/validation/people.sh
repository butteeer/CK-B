#!/bin/bash
# person NAME SHELL GROUP...: an active person has exactly these groups

. "$(dirname "$0")/project.sh"
person() {
  local name=$1 shell=$2 found
  shift 2
  [ "$(docker exec web1 getent passwd "$name" | cut -d: -f7)" = "$shell" ] || { echo "$name does not exist, or has the wrong shell"; exit 1; }
  found=$(docker exec web1 id -nG "$name" | tr ' ' '\n' | grep -vx "$name" | sort | tr '\n' ' ')
  [ "${found% }" = "$*" ] || { echo "$name is in the groups: $found"; exit 1; }
}
gone() { if docker exec web1 getent passwd "$1" > /dev/null || docker exec web1 test -e "/home/$1"; then echo "$1 or the home folder still exists"; exit 1; fi; }
