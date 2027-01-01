#!/bin/bash
# No errors left, and all photos are there

docker exec -i server01 bash -s <<'EOF'
e2fsck -fn /srv/disks/photos.img > /dev/null 2>&1 || { echo "The file system still has errors"; exit 1; }
mkdir -p /tmp/practice-check; trap 'rm -rf /tmp/practice-check' EXIT
debugfs -R 'rdump / /tmp/practice-check' /srv/disks/photos.img > /dev/null 2>&1
for number in $(seq 40); do
  [ "$(cat "/tmp/practice-check/$((2025 + number % 2))/photo-$number.txt")" = "Photo $number" ] || { echo "photo-$number.txt is missing"; exit 1; }
done
EOF
