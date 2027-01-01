#!/bin/bash
# headers PATH: all headers of an answer, in lower case
# expect PATH HEADER VALUE: the header is there once, with this value

address=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' server01)
headers() { curl -sk --max-time 5 -o /dev/null -D - "https://$address$1" | tr -d '\r' | tr '[:upper:]' '[:lower:]'; }
expect() {
  local found
  found=$(headers "$1" | sed -n "s/^$2: *//p")
  [[ "$found" =~ ^$3$ ]] || { echo "$1, $2: '$found'"; exit 1; }
}
