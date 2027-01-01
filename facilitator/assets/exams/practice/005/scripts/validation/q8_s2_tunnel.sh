#!/bin/bash
# The tunnel leads to the service on db01

answer=$(timeout 5 nc -w 3 127.0.0.1 15432 < /dev/null)
[ "$answer" = 'orders database on db01' ] || { echo "No answer on 127.0.0.1:15432"; exit 1; }
