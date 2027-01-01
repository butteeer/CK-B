#!/bin/bash
# Question 8: Repair a script that breaks on spaces

practice-machines start server01
docker exec -i server01 bash -s <<'EOF'
cat > /usr/local/bin/archive-invoices <<'END'
#!/bin/bash
# Moves all PDF files below FROM to TO/<year of the last change>
# Usage: archive-invoices FROM TO

count=0
for file in $(find $1 -name *.pdf); do
  year=$(date -r $file +%Y)
  mkdir -p $2/$year
  mv $file $2/$year/
  count=$((count + 1))
done
echo $count files moved
END
chmod 755 /usr/local/bin/archive-invoices
mkdir -p "/srv/invoices/inbox/North and South" /srv/invoices/archive
cd /srv/invoices/inbox
add() { echo "$1" > "$1"; touch -d "$2-06-15" "$1"; }
add 1001.pdf 2025
add 'March 2025.pdf' 2025
add 'North and South/Invoice 12.pdf' 2026
add 'North and South/Offer * final.pdf' 2026
add "Anna's order.pdf" 2026
add 'read me.txt' 2026
chown -R admin: /srv/invoices /usr/local/bin/archive-invoices
EOF
