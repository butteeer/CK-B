#!/bin/bash
# The template follows the inventory

. "$(dirname "$0")/template.sh"
extra=$(mktemp); trap 'rm -f "$log" "$extra"; timeout 60 ansible-playbook site.yml > /dev/null 2>&1' EXIT
printf '%s\n' '[db]' 'db3 db_address=10.0.5.13' > "$extra"
play_ok -i hosts -i "$extra" site.yml -e env=test
expect web1 'name=web1 port=8080 workers=2 databases=10.0.5.11:5432,10.0.5.12:5432,10.0.5.13:5432 debug=on'
expect web2 'name=web2 port=9090 workers=6 databases=10.0.5.11:5432,10.0.5.12:5432,10.0.5.13:5432 debug=on'
