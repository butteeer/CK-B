#!/bin/bash
# Question 2: Find files that everybody can change

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
mkdir -p /srv/shop/{config,"price lists",uploads,bin,.cache/old}
cd /srv/shop
echo 'currency=EUR' > config/shop.conf
echo 'token=practice-only' > config/payment.conf
echo 'notes' > "price lists/summer 2026.csv"
echo 'notes' > "price lists/winter 2026.csv"
printf '#!/bin/sh\necho backup\n' > bin/backup.sh
printf '#!/bin/sh\necho import\n' > bin/import.sh
echo 'session' > .cache/old/session.dat
echo 'photo' > uploads/photo.txt
chown -R www-data:www-data .
chmod 755 . config "price lists" bin .cache .cache/old
chmod 1777 uploads
chmod 644 config/shop.conf "price lists/winter 2026.csv" uploads/photo.txt
chmod 666 config/payment.conf .cache/old/session.dat
chmod 662 "price lists/summer 2026.csv"
chmod 777 bin/backup.sh
chmod 755 bin/import.sh
ln -s config/shop.conf current.conf
EOF
