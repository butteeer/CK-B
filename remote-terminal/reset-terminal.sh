#!/bin/sh
# Closes open terminals and removes everything the user left on this machine.
# Runs as candidate, when an exam or practice session ends.

ps -o pid,tty | awk 'NR > 1 && $2 != "?" {print $1}' | xargs -r kill -KILL 2> /dev/null
find /home/candidate -mindepth 1 -delete
find /tmp -mindepth 1 -user candidate -delete
exit 0
