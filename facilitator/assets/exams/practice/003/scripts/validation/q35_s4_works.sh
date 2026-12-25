#!/bin/bash
# The status page still works

docker run --rm -e API_KEY=test --entrypoint sh status-page:2.0 -c '[ "$(id -u)" != 0 ] && { sh /app/server.sh & sleep 1; wget -T 2 -qO- http://127.0.0.1:8080; }' 2> /dev/null | grep -q 'All systems are running'
