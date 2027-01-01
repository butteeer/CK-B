#!/bin/bash
# The loader still finds the library when its cache is built again

docker exec server01 ldconfig
docker exec -u nobody server01 env -i /usr/local/bin/ledger 2>&1 | grep -q 'library version 2' || { echo "It stops working after ldconfig"; exit 1; }
