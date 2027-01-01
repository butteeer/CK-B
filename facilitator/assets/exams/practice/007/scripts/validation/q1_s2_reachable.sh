#!/bin/bash
# Ansible reaches all servers, and knows their ports

cd /tmp/exam/ansible || exit 1
ansible-inventory --list 2> /dev/null | python3 -c '
import json, sys
hosts = json.load(sys.stdin)["_meta"]["hostvars"]
for host, port in (("web1", "8080"), ("web2", "9090"), ("database", "None")):
    found = str(hosts.get(host, {}).get("http_port"))
    if found != port: sys.exit(f"http_port of {host} is {found}")
' || exit 1
names=$(timeout 30 ansible shop -o -m command -a hostname 2> /dev/null | grep -c 'rc=0')
[ "$names" = 3 ] || { echo "Ansible reaches $names of 3 servers"; exit 1; }
timeout 20 ansible database -o -m command -a hostname 2> /dev/null | grep -q 'db1$' || { echo "database does not lead to the server db1"; exit 1; }
