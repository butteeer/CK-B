#!/bin/bash
# Question 7: Find programs with special rights

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
{
  echo '# Programs that may run with special rights (setuid, setgid or capabilities)'
  find / -xdev -type f -perm /6000
  getcap -r / 2> /dev/null | cut -d' ' -f1
  echo /opt/monitor/check-ports
} | sort -u > /etc/approved-programs
mkdir -p /opt/monitor /opt/tools "/srv/shared/old versions" /usr/local/lib/report
cp /usr/bin/ss /opt/monitor/check-ports;  setcap cap_net_raw=ep /opt/monitor/check-ports
cp /usr/bin/find /usr/local/bin/search-files; chmod 4755 /usr/local/bin/search-files
cp /usr/bin/python3.10 /usr/local/lib/report/render; setcap cap_setuid,cap_dac_override=ep /usr/local/lib/report/render
cp /usr/bin/id "/srv/shared/old versions/id"; chmod 4711 "/srv/shared/old versions/id"
cp /usr/bin/cat /opt/tools/show-log; chgrp shadow /opt/tools/show-log; chmod 2755 /opt/tools/show-log
# Looks dangerous, but is not: the bit has no effect on a folder
chmod 2775 /opt/tools
EOF
