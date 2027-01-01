#!/bin/bash
# Question 3: Manage users with a playbook

. "$(dirname "$0")/project.sh"
printf '%s\n' '[web]' web1 web2 > hosts
servers web1 web2
for server in web1 web2; do docker exec "$server" useradd -m -s /bin/bash oldadmin; done
