#!/bin/bash
# The script works with difficult names, in any folder

docker exec -i server01 bash -s <<'EOF'
mkdir -p "/tmp/practice-check/my inbox/a  b" /tmp/practice-check/other
trap 'rm -rf /tmp/practice-check' EXIT
cd /tmp/practice-check || exit 1
add() { echo "$1" > "my inbox/$1"; touch -d "$2-03-01" "my inbox/$1"; }
add 'plain.pdf' 2024
add 'two  spaces.pdf' 2024
add 'star * and ?.pdf' 2023
add "a  b/it's \"new\".pdf" 2023
add 'note.txt' 2024
# A file here must not change what the script searches for
cd other && touch here.pdf
output=$(timeout 10 /usr/local/bin/archive-invoices "/tmp/practice-check/my inbox" "/tmp/practice-check/my archive" 2>&1)
cd /tmp/practice-check || exit 1
for file in '2024/plain.pdf' '2024/two  spaces.pdf' '2023/star * and ?.pdf' "2023/it's \"new\".pdf"; do
  [ -f "my archive/$file" ] || { echo "$file is not in the archive"; exit 1; }
done
[ -f 'my inbox/note.txt' ] && [ -f other/here.pdf ] || { echo "A wrong file was moved"; exit 1; }
[ "$(find 'my archive' -type f | wc -l)" = 4 ] || { echo "The archive has other files"; exit 1; }
[ "$output" = '4 files moved' ] || { echo "The output is: $output"; exit 1; }
EOF
