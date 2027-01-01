#!/bin/bash
# The special rights are gone, the programs and the approved rights are not

docker exec -i server01 bash -s <<'EOF'
for program in /opt/tools/show-log "/srv/shared/old versions/id" /usr/local/bin/search-files /usr/local/lib/report/render; do
  [ -x "$program" ] || { echo "$program is missing or cannot be started"; exit 1; }
done
present=$({ find / -xdev -type f -perm /6000; getcap -r / 2> /dev/null | cut -d' ' -f1; } | sort -u)
approved=$(grep '^/' /etc/approved-programs | sort -u)
diff <(echo "$approved") <(echo "$present") || { echo "The programs with special rights differ from the approved ones"; exit 1; }
EOF
