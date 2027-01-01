#!/bin/bash
# The unchanged program works as the user stock

docker exec -i server01 sha256sum --quiet -c - < /opt/practice/program.sha256 || { echo "The program was changed"; exit 1; }
output=$(docker exec -u stock server01 /usr/local/bin/stock-sync 2>&1)
[ "$output" = 'stock-sync: Hamburg is up to date' ] || { echo "The output is: $output"; exit 1; }
