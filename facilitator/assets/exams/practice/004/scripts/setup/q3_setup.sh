#!/bin/bash
# Question 3: Back up a website without its cache

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
useradd -m editor
mkdir -p /srv/website/{cache/pages,docs/cache,images} /backup
echo '<h1>Welcome</h1>' > /srv/website/index.html
echo 'How our cache works' > /srv/website/docs/cache/about.html
echo 'token=practice' > /srv/website/.settings
head -c 20000 /dev/urandom > /srv/website/images/logo.png
head -c 3000000 /dev/urandom > /srv/website/cache/pages/1.bin
chown -R editor: /srv/website
chown root: /srv/website/.settings
chmod 600 /srv/website/.settings
chmod 750 /srv/website/docs
chown admin: /backup
EOF
