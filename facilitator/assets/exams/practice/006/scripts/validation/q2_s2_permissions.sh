#!/bin/bash
# Only the right of the others to write is gone

now=$(docker exec server01 find /srv/shop -printf '%m %u %g %y %P\n' | LC_ALL=C sort)
expected='1777 www-data www-data d uploads
644 www-data www-data f config/shop.conf
644 www-data www-data f price lists/winter 2026.csv
644 www-data www-data f uploads/photo.txt
660 www-data www-data f price lists/summer 2026.csv
664 www-data www-data f .cache/old/session.dat
664 www-data www-data f config/payment.conf
755 www-data www-data d .cache
755 www-data www-data d .cache/old
755 www-data www-data d bin
755 www-data www-data d config
755 www-data www-data d price lists
755 www-data www-data d
755 www-data www-data f bin/import.sh
775 www-data www-data f bin/backup.sh
777 root root l current.conf'
diff <(sed 's/ *$//' <<< "$now" | LC_ALL=C sort) <(LC_ALL=C sort <<< "$expected") || { echo "The permissions are not as expected"; exit 1; }
