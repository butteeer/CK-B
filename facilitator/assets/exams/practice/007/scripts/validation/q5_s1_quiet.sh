#!/bin/bash
# Without a change, nginx is left alone

. "$(dirname "$0")/reloads.sh"
play_ok site.yml
id=$(main); before=$(reloads)
[ -n "$id" ] || { echo "nginx does not run"; exit 1; }
play_ok site.yml
unchanged
[ "$(main)" = "$id" ] && [ "$(reloads)" = "$before" ] || { echo "nginx was restarted or reloaded without a change"; exit 1; }
