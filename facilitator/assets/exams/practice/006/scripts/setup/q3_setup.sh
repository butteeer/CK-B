#!/bin/bash
# Question 3: Find the password that was guessed

practice-machines start server01
docker exec -i server01 python3 - <<'EOF'
import os, random, shutil
random.seed(41)
start = 6 * 3600
lines = []
def add(second, text): lines.append((second, f"sshd[{random.randint(2000, 60000)}]: {text}"))
def fail(second, user, address, known=True):
    add(second, f"Failed password for {'' if known else 'invalid user '}{user} from {address} port {random.randint(30000, 60000)} ssh2")
def accept(second, user, address, method="password"):
    add(second, f"Accepted {method} for {user} from {address} port {random.randint(30000, 60000)} ssh2")
# Much noise, without success
for i in range(412): fail(start + i * 9, random.choice(["root", "test", "oracle", "ubuntu"]), "203.0.113.77", False)
# The one that got in. Before that, it also tried other names.
for i in range(18): fail(start + 4000 + i * 7, "anna", "198.51.100.23")
for i in range(46): fail(start + 4200 + i * 7, "backup", "198.51.100.23")
accept(start + 4530, "backup", "198.51.100.23")
accept(start + 9000, "backup", "198.51.100.23")
# Employees with typing errors
for user, address, errors, at in (("anna", "192.0.2.14", 2, 7200), ("jonas", "192.0.2.31", 3, 8100), ("mia", "192.0.2.45", 1, 9900), ("anna", "192.0.2.14", 1, 15000)):
    for i in range(errors): fail(start + at + i * 6, user, address)
    accept(start + at + errors * 6, user, address)
for i in range(60): accept(start + 300 + i * 290, "deploy", "192.0.2.60", "publickey")
lines.sort(key=lambda x: x[0])
with open("/var/log/auth.log", "w") as log:
    for s, text in lines: log.write(f"Dec 14 {s // 3600:02}:{s // 60 % 60:02}:{s % 60:02} server01 {text}\n")
shutil.chown("/var/log/auth.log", "root", "adm"); os.chmod("/var/log/auth.log", 0o640)
EOF
