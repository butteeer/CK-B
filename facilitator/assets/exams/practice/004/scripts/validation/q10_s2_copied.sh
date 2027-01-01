#!/bin/bash
# The file from the image

[ "$(docker exec server01 cat /home/admin/index.txt)" = 'The album has 40 photos' ] || { echo "index.txt is missing or wrong"; exit 1; }
