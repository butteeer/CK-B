#!/bin/bash
# Validate script for Question 15, Step 2: Check if .dockerignore keeps the right files out of the image

if [ ! -f /tmp/exam/q15/.dockerignore ]; then
  echo "❌ File does not exist at /tmp/exam/q15/.dockerignore"
  exit 1
fi

# Let Docker itself decide what the file excludes, with sample files in an empty folder
context=$(mktemp -d) || exit 1
image="dockerignore-check:$$"
cleanup() {
  docker rm -f "dockerignore-check-$$" &> /dev/null
  docker rmi -f "$image" &> /dev/null
  rm -rf "${context:?}"
}
trap cleanup EXIT
mkdir -p "$context"/{src,tests,logs,node_modules/express}
touch "$context"/{package.json,src/index.js,README.md,tests/test.js,logs/app.log,node_modules/express/index.js}
cp /tmp/exam/q15/.dockerignore "$context/"

printf 'FROM scratch\nCOPY . /context/\nCMD ["none"]\n' | docker build -q -t "$image" -f - "$context" &> /dev/null
if ! docker create --name "dockerignore-check-$$" "$image" &> /dev/null; then
  echo "❌ .dockerignore excludes everything, or is not valid"
  exit 1
fi
files=$(docker export "dockerignore-check-$$" | tar -t)

for file in package.json src/index.js; do
  if ! grep -qx "context/$file" <<< "$files"; then
    echo "❌ .dockerignore excludes $file, which the app needs"
    exit 1
  fi
done
for file in node_modules/express/index.js tests/test.js logs/app.log README.md; do
  if grep -qx "context/$file" <<< "$files"; then
    echo "❌ .dockerignore does not exclude $file"
    exit 1
  fi
done

echo "✅ .dockerignore keeps the unneeded files out of the image"
exit 0
