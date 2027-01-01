#!/bin/bash
# The playbook does this on a server that is still in the old state, and then changes nothing more

. "$(dirname "$0")/playbook.sh"
[ -f ssh.yml ] || fail "ssh.yml does not exist"
docker exec -i web3 bash -s > /dev/null 2>&1 <<'EOF'
cp -r /root/ssh-before/. /etc/ssh/
for file in /etc/ssh/sshd_config.d/*; do [ -e "/root/ssh-before/sshd_config.d/$(basename "$file")" ] || rm -f "$file"; done
gpasswd -d admin ssh-users; groupdel ssh-users
kill -HUP "$(cat /run/sshd.pid)"
sleep 0.5; for _ in $(seq 50); do ss -ltn | grep -q ':22 ' && break; sleep 0.1; done
EOF
play
"$(dirname "$0")/q2_s1_secure.sh" || exit 1
play
grep -qE '^web3 .*ok=[1-9]' "$log" || fail "The playbook does not run on all servers"
! grep -qE 'changed=[1-9]' "$log" || fail "The playbook changes something again: $(grep -m1 '^changed' "$log")"
