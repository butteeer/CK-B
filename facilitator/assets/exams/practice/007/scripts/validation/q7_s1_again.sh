#!/bin/bash
# The second run reports no changes

. "$(dirname "$0")/project.sh"
play_ok setup.yml
play_ok setup.yml
grep -qE '^web1 .*ok=[1-9]' "$log" || { echo "The playbook does nothing on web1"; exit 1; }
unchanged
docker exec web1 test -s /srv/shop/theme/colors.css || { echo "The theme is missing"; exit 1; }
