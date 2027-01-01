#!/bin/bash
# The role does the work, and the playbook only uses it

. "$(dirname "$0")/role.sh"
[ -d roles/website/tasks ] || { echo "The role roles/website does not exist"; exit 1; }
grep -qE '^[[:space:]]+(ansible\.builtin\.)?(template|service|copy):' site.yml && { echo "site.yml still has its own tasks"; exit 1; }
play_ok site.yml
[ "$(answer 8080)" = 'Flower shop (prod)' ] || { echo "The website answers: $(answer 8080)"; exit 1; }
play_ok site.yml
unchanged
