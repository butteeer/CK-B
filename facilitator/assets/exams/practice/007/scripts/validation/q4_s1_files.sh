#!/bin/bash
# Both servers have their own settings

. "$(dirname "$0")/template.sh"
play_ok site.yml
expect web1 'name=web1 port=8080 workers=2 databases=10.0.5.11:5432,10.0.5.12:5432'
expect web2 'name=web2 port=9090 workers=6 databases=10.0.5.11:5432,10.0.5.12:5432'
for server in web1 web2; do
  [ "$(docker exec "$server" stat -c '%U %G %a' /etc/shop/shop.conf)" = 'root www-data 640' ] || { echo "$server: wrong owner, group or permissions"; exit 1; }
done
