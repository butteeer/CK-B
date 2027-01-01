#!/bin/bash
# Works for every user, without extra settings

docker exec -i server01 sha256sum --quiet -c - < /opt/practice/program.sha256 || { echo "The program was changed"; exit 1; }
for user in admin nobody; do
  output=$(docker exec -u "$user" server01 env -i /usr/local/bin/ledger 2>&1)
  [ "$output" = 'ledger, library version 2, balance 1204' ] || { echo "As $user: $output"; exit 1; }
done
