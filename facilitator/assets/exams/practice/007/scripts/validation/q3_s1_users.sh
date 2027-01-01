#!/bin/bash
# The playbook creates and removes the users, on every server

. "$(dirname "$0")/project.sh"
# Start again, to see what the playbook does
docker exec web2 bash -c 'userdel -r kim; userdel -r noor; groupdel release; id oldadmin || useradd -m oldadmin' > /dev/null 2>&1
play_ok users.yml
for server in web1 web2; do
  docker exec -i "$server" bash -s <<'EOF' || { echo "on $(hostname), $server"; exit 1; }
for user in kim:2001 noor:2002; do
  entry=$(getent passwd "${user%%:*}")
  [ "$(cut -d: -f3,7 <<< "$entry")" = "${user##*:}:/bin/bash" ] || { echo "${user%%:*} is missing, or has the wrong ID or shell"; exit 1; }
  id -nG "${user%%:*}" | grep -qw release || { echo "${user%%:*} is not in the group release"; exit 1; }
done
getent passwd oldadmin > /dev/null && { echo "oldadmin still exists"; exit 1; }
[ ! -e /home/oldadmin ] || { echo "The home folder of oldadmin still exists"; exit 1; }
EOF
done
