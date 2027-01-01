#!/bin/bash
# Question 12: Find out who changed a file

practice-machines start server01
docker exec -i server01 python3 - <<'EOF'
import os, random, subprocess
for uid, name in ((1601, "amira"), (1602, "jonas"), (1603, "mia")):
    subprocess.run(["useradd", "-m", "-u", str(uid), "-s", "/bin/bash", name], check=True)
os.makedirs("/etc/shop", exist_ok=True)
open("/etc/shop/payout.conf", "w").write("account=DE00 0000 0000 0000 0000 99\n")
random.seed(12)
start, number = 1797253200, 5000  # 2026-12-14 13:00 UTC
records = []
def event(second, *lines):
    global number
    number += 1
    for line in lines: records.append((second, number, line))
def login(second, auid, ses, address):
    event(second, f'type=USER_LOGIN msg=audit({{t}}): pid={3000 + ses} uid=0 auid={auid} ses={ses} subj=unconfined msg=\'op=login id={auid} exe="/usr/sbin/sshd" hostname={address} addr={address} terminal=ssh res=success\'')
def access(second, auid, uid, ses, program, path, key, write):
    comm = os.path.basename(program)
    event(second,
      f'type=SYSCALL msg=audit({{t}}): arch=c000003e syscall=257 success=yes exit=3 a0=ffffff9c a1=55d0 a2={"241" if write else "0"} a3=1b6 items=1 ppid={4000 + ses} pid={number + 900} auid={auid} uid={uid} gid={uid} euid={uid} suid={uid} fsuid={uid} egid={uid} sgid={uid} fsgid={uid} tty=pts{ses % 5} ses={ses} comm="{comm}" exe="{program}" subj=unconfined key="{key}"',
      f'type=CWD msg=audit({{t}}): cwd="/home"',
      f'type=PATH msg=audit({{t}}): item=0 name="{path}" inode=2210 dev=fd:00 mode=0100644 ouid=0 ogid=0 rdev=00:00 nametype=NORMAL cap_fp=0 cap_fi=0 cap_fe=0 cap_fver=0 cap_frootid=0')
login(10, 1601, 71, "192.0.2.14"); login(40, 1602, 72, "192.0.2.31"); login(95, 1603, 73, "192.0.2.45")
login(2000, 1602, 74, "198.51.100.8"); login(2600, 1601, 75, "192.0.2.14")
for i in range(160):
    auid, ses = random.choice(((1601, 71), (1602, 72), (1603, 73)))
    access(120 + i * 30, auid, random.choice((auid, 0)), ses, random.choice(("/usr/bin/cat", "/usr/bin/vim.tiny", "/usr/bin/rsync")), random.choice(("/etc/shop/shop.conf", "/etc/shop/colors.conf")), "shop-config", random.random() < .3)
# Reading is not changing
access(1500, 1603, 0, 73, "/usr/bin/cat", "/etc/shop/payout.conf", "shop-config", False)
access(2900, 1601, 0, 75, "/usr/bin/less", "/etc/shop/payout.conf", "shop-config", False)
# The change: jonas, with the rights of root, from an address of somebody else
access(2317, 1602, 0, 74, "/usr/bin/sed", "/etc/shop/payout.conf", "shop-config", True)
records.sort(key=lambda r: (r[0], r[1]))
os.makedirs("/var/log/audit", exist_ok=True)
with open("/var/log/audit/audit.log", "w") as log:
    for second, n, line in records: log.write(line.replace("{t}", f"{start + second}.{n % 1000:03}:{n}") + "\n")
os.chmod("/var/log/audit/audit.log", 0o600)
EOF
