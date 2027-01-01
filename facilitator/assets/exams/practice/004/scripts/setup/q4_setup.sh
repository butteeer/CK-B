#!/bin/bash
# Question 4: Share a folder with a team

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
groupadd design
useradd -m -G design amira
useradd -m -G design jonas
useradd -m auditor
useradd -m guest
mkdir -p /srv/projects/brochure/drafts
echo 'Version 1' > /srv/projects/brochure/text.md
echo 'Blue or green?' > /srv/projects/brochure/drafts/colors.md
chown -R amira: /srv/projects/brochure
chmod 600 /srv/projects/brochure/text.md
EOF
