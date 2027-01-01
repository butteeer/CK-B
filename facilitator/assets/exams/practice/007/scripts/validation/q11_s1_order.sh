#!/bin/bash
# One server after the other, and the next only when the one before is ready

. "$(dirname "$0")/project.sh"
for server in web1 web2 web3; do docker exec "$server" bash -c ': > /var/log/shop-update.log; rm -f /etc/shop-broken'; done
version=5.$RANDOM
play_ok update.yml -e "version=$version"
for server in web1 web2 web3; do
  [ "$(docker exec "$server" cat /var/www/html/version 2> /dev/null)" = "$version" ] || { echo "$server does not have the new version when the run ends"; exit 1; }
done
events=$(for server in web1 web2 web3; do docker exec "$server" cat /var/log/shop-update.log; done | sort -n | cut -d' ' -f2 | tr '\n' ' ')
[ "$events" = 'stop ready stop ready stop ready ' ] || { echo "More than one server was down at the same time: $events"; exit 1; }
