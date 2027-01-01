#!/bin/bash
# User ID, home folder and shell

IFS=: read -r _ _ uid _ _ home shell < <(docker exec server01 getent passwd deploy)
[ "$uid" = 1500 ] || { echo "The user ID is '$uid'"; exit 1; }
[ "$home" = /srv/deploy ] && [ "$shell" = /bin/bash ] || { echo "Home folder or shell is wrong"; exit 1; }
docker exec -u deploy server01 test -d /srv/deploy -a -w /srv/deploy || { echo "deploy cannot write to its home folder"; exit 1; }
