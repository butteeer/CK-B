#!/bin/bash
# try SERVICE EXPECTED STEP...

folder=$(dirname "$0")
try() {
  local service=$1 expected=$2 result
  shift 2
  result=$(docker exec -i server01 python3 - "$service" reset "$@" < "$folder/pam.py")
  [ "$result" = "$expected" ] || { echo "$service, $*: $result instead of $expected"; exit 1; }
}
