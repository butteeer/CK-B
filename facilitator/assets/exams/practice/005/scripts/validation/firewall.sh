#!/bin/bash
# try MACHINE ADDRESS PORT open|closed...: all connections at the same time

failed=$(mktemp)
try() {
  local state=closed
  ip netns exec "$1" curl -s -o /dev/null --max-time 1.5 "http://$2:$3/" && state=open
  [ "$state" = "$4" ] || echo "From $1, $2 port $3 is $state" >> "$failed"
}
result() {
  wait
  cat "$failed"
  [ ! -s "$failed" ]; local status=$?
  rm -f "$failed"
  exit $status
}
