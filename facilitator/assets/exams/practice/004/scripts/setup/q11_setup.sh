#!/bin/bash
# Question 11: Give a program its library back

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /opt/ledger/bin /opt/ledger/vendor/lib /usr/local/lib/old
install -m 755 /usr/local/share/practice/ledger /opt/ledger/bin/ledger
install -m 644 /usr/local/share/practice/libledger.so.2.1 /opt/ledger/vendor/lib/
install -m 644 /usr/local/share/practice/libledger.so.1.4 /usr/local/lib/old/
ln -s libledger.so.1.4 /usr/local/lib/old/libledger.so.2
ln -s /opt/ledger/bin/ledger /usr/local/bin/ledger
EOF
# For the check. The originals must not be lying around on the server.
mkdir -p /opt/practice
docker exec server01 sha256sum /opt/ledger/bin/ledger > /opt/practice/program.sha256
docker exec server01 rm -rf /usr/local/share/practice
