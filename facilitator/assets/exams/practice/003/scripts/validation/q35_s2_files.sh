#!/bin/bash
# The image only contains the files it needs

[ "$(docker run --rm --entrypoint sh status-page:2.0 -c 'cd /app && find . -type f | sort | xargs' 2> /dev/null)" = "./public/index.html ./server.sh" ]
