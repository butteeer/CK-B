#!/bin/bash
# Question 38: Close what a machine does not need

mkdir -p /tmp/exam /opt/practice/lib /opt/practice/tools /opt/practice/etc
names=(calendar-sync print-queue status-feed); listener=/opt/practice/lib/${names[RANDOM % 3]}
for name in "${names[@]}"; do
cat > /opt/practice/lib/$name <<'EOF'
#!/usr/bin/python3
import socket
server = socket.create_server(("0.0.0.0", 7070))
while True:
    server.accept()[0].close()
EOF
done
chmod 755 /opt/practice/lib/*
echo "$listener" > /tmp/exam/.listener
setsid nohup "$listener" > /dev/null 2>&1 < /dev/null &
tools=(backup cleanup report rotate); special=/opt/practice/tools/${tools[RANDOM % 4]}
for name in "${tools[@]}"; do cp /usr/bin/id /opt/practice/tools/$name; done
chmod 755 /opt/practice/tools/*; chmod u+s "$special"
printf 'server=mail.example\nuser=robot\npassword=%s\n' "$(openssl rand -hex 8)" > /opt/practice/etc/mail.conf
chmod 666 /opt/practice/etc/mail.conf
sha256sum /opt/practice/etc/mail.conf > /tmp/exam/.mail-conf
sleep 1
