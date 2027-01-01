#!/bin/bash
# groups EXPECTED: compare the groups of the inventory

cd /tmp/exam/ansible || exit 1
groups_are() {
  ansible-inventory --list 2> /dev/null | python3 -c '
import json, sys
data = json.load(sys.stdin)
expected = json.loads(sys.argv[1])
hosts = set(data["_meta"]["hostvars"])
wanted = {h for members in expected.values() for h in members}
if hosts != wanted: sys.exit(f"The inventory has the containers {sorted(hosts)}")
for group, members in expected.items():
    found = sorted(data.get(group, {}).get("hosts", []))
    if found != sorted(members): sys.exit(f"The group {group} has the members {found}")
' "$1"
}
