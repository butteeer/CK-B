#!/bin/bash
# Question 23: Close the old ways into a node

. "$(dirname "$0")/../vm.sh"
on worker1 <<'EOF' || { echo "ERROR: worker1 could not be prepared"; exit 1; }
# An old program as a package of its own, with a service and an open port
work=$(mktemp -d) && mkdir -p "$work/DEBIAN" "$work/usr/lib/systemd/system" "$work/usr/share/old-file-share/files"
printf 'Package: old-file-share\nVersion: 1.4\nArchitecture: all\nMaintainer: CK-B <ck-b@example.com>\nDepends: python3\nDescription: Shares files in the network\n' > "$work/DEBIAN/control"
printf '#!/bin/sh\nsystemctl disable --now old-file-share > /dev/null 2>&1\nexit 0\n' > "$work/DEBIAN/prerm"
chmod 755 "$work/DEBIAN/prerm" && echo 'Lunch menu' > "$work/usr/share/old-file-share/files/menu.txt"
cat > "$work/usr/lib/systemd/system/old-file-share.service" <<'UNIT'
[Unit]
Description=Shares files in the network
[Service]
ExecStart=/usr/bin/python3 -m http.server 2121 --directory /usr/share/old-file-share/files
DynamicUser=yes
[Install]
WantedBy=multi-user.target
UNIT
dpkg-deb --root-owner-group --build "$work" /tmp/old.deb > /dev/null && dpkg -i /tmp/old.deb > /dev/null 2>&1 || exit 1
rm -rf "$work" /tmp/old.deb
systemctl daemon-reload && systemctl enable --now old-file-share 2> /dev/null

# root can sign in from everywhere, without a password
passwd -d root > /dev/null
echo 'PermitRootLogin yes' > /etc/ssh/sshd_config.d/05-old.conf
systemctl reload ssh

id helper > /dev/null 2>&1 || useradd -m -s /bin/bash helper
echo 'helper ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/helper && chmod 440 /etc/sudoers.d/helper
usermod -aG sudo helper
EOF
# Everything has to be as bad as the question says
open() { on worker1 <<< 'curl -sf -m 3 -o /dev/null http://127.0.0.1:2121 && sudo -u helper sudo -n true' && as_root; }
as_root() { ssh -n -q -o BatchMode=no -o NumberOfPasswordPrompts=0 -o ConnectTimeout=5 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null root@worker1 true; }
within 30 open || { echo "ERROR: worker1 is not open"; exit 1; }
