#!/bin/bash
# Groups and their members

cd /tmp/exam/ansible && ansible-inventory --list 2> /dev/null | python3 -c '
import json, sys
data = json.load(sys.stdin)
def members(group, seen=()):
    entry = data.get(group, {})
    found = set(entry.get("hosts", []))
    for child in entry.get("children", []): found |= members(child)
    return found
for group, expected in (("web", {"web1", "web2"}), ("db", {"database"}), ("shop", {"web1", "web2", "database"}), ("all", {"web1", "web2", "database"})):
    if members(group) != expected: sys.exit(f"The group {group} has the members {sorted(members(group))}")
if set(data["shop"].get("children", [])) != {"web", "db"}: sys.exit("shop is not made of the groups web and db")
'
