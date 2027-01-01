#!/bin/bash
# Question 10: Repair a damaged file system

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /tmp/photos/2025 /tmp/photos/2026 /srv/disks
for number in $(seq 40); do echo "Photo $number" > "/tmp/photos/$((2025 + number % 2))/photo-$number.txt"; done
echo 'The album has 40 photos' > /tmp/photos/index.txt
mkfs.ext4 -q -b 1024 -d /tmp/photos /srv/disks/photos.img 64M
rm -rf /tmp/photos
# The main superblock and its first copy
for block in 1 8193; do dd if=/dev/zero of=/srv/disks/photos.img bs=1024 seek=$block count=1 conv=notrunc status=none; done
chown -R admin: /srv/disks
EOF
