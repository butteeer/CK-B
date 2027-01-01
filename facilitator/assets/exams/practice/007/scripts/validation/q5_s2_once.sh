#!/bin/bash
# After a change, nginx is reloaded once, without a stop

. "$(dirname "$0")/reloads.sh"
trap 'rm -f "$log"; timeout 60 ansible-playbook site.yml > /dev/null 2>&1' EXIT
play_ok site.yml
id=$(main); before=$(reloads)
number=$RANDOM
play_ok site.yml -e "greeting=Hello-$number cache_time=$number"
after=$(reloads)
page | grep -q "Hello-$number" && page | grep -q "max-age=$number" || { echo "nginx does not use the new settings"; exit 1; }
[ "$(main)" = "$id" ] || { echo "nginx was stopped. A reload is enough."; exit 1; }
[ $((after - before)) = 1 ] || { echo "nginx was reloaded $((after - before)) times"; exit 1; }
# Only the second file
play_ok site.yml -e "greeting=Hello-$number cache_time=1$number"
[ $(($(reloads) - after)) = 1 ] && page | grep -q "max-age=1$number" || { echo "nginx was not reloaded after a change of the cache settings"; exit 1; }
