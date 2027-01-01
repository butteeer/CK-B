#!/bin/bash
# It also works for new servers, and the role still has its own default

"$(dirname "$0")/q6_s1_values.sh" > /dev/null || { echo "The values of the three servers are not right"; exit 1; }
. "$(dirname "$0")/project.sh"
work=$(mktemp -d); trap 'rm -rf "$log" "$work" /tmp/exam/limits/web77.conf /tmp/exam/limits/other.conf' EXIT
printf '%s\n' '[web]' 'web77 ansible_connection=local' > "$work/extra"
play_ok -i hosts -i "$work/extra" site.yml
[ "$(cat /tmp/exam/limits/web77.conf)" = max_clients=500 ] || { echo "A new server in the group web gets $(cat /tmp/exam/limits/web77.conf)"; exit 1; }
cp -r roles "$work/"
printf '%s\n' '- hosts: all' '  gather_facts: false' '  roles: [limits]' > "$work/play.yml"
echo 'other ansible_connection=local' > "$work/alone"
play_ok -i "$work/alone" "$work/play.yml"
[ "$(cat /tmp/exam/limits/other.conf)" = max_clients=50 ] || { echo "In another project, the role does not use its own value 50"; exit 1; }
