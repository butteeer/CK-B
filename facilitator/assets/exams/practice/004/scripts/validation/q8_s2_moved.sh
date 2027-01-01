#!/bin/bash
# The real invoices are in the archive

docker exec -i server01 bash -s <<'EOF'
cd /srv/invoices || exit 1
for file in '2025/1001.pdf' '2025/March 2025.pdf' '2026/Invoice 12.pdf' '2026/Offer * final.pdf' "2026/Anna's order.pdf"; do
  [ -f "archive/$file" ] || { echo "$file is not in the archive"; exit 1; }
done
[ -f 'inbox/read me.txt' ] || { echo "read me.txt was moved"; exit 1; }
EOF
