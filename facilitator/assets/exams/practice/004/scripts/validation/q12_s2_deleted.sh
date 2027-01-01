#!/bin/bash
# Nothing that did not exist on Tuesday evening

found=$(docker exec server01 find /srv/notes -type f -printf '%P\n' | sort | tr '\n' ' ')
[ "$found" = 'ideas/garden.txt ideas/tuesday.txt monday.txt plan.txt ' ] || { echo "Found: $found"; exit 1; }
