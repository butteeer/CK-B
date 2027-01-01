#!/bin/bash
# Question 2: Secure SSH on three servers

rm -rf /tmp/exam/ssh
mkdir -p /tmp/exam/ssh /opt/practice && cd /tmp/exam/ssh || exit 1
printf '%s\n' '[defaults]' 'inventory = hosts' 'interpreter_python = auto_silent' 'pipelining = true' > ansible.cfg
printf '%s\n' '[servers]' web1 web2 web3 > hosts
for server in web1 web2 web3; do practice-machines start $server & done
wait
for server in web1 web2 web3; do
  docker exec -i $server bash -s <<'EOF'
useradd -m -s /bin/bash maria
echo 'maria:Winter-2026' | chpasswd
cp -r /home/admin/.ssh /home/maria/ && chown -R maria:maria /home/maria/.ssh
[ "$(hostname)" != web3 ] || printf '%s\n' '# Added by the support, please remove later' 'PasswordAuthentication yes' 'PermitRootLogin yes' > /etc/ssh/sshd_config.d/05-support.conf
cp -r /etc/ssh /root/ssh-before
kill -HUP "$(cat /run/sshd.pid)"
# It is closed for a moment while it starts again
sleep 0.5; for _ in $(seq 50); do ss -ltn | grep -q ':22 ' && break; sleep 0.1; done
EOF
done
