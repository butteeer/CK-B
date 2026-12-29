#!/bin/bash
# Validate script for Question 15, Step 3: Check if the optimized image is small and still works

# Size of the image from the original Dockerfile, measured with Docker 29. Building it here would take minutes.
ORIGINAL_MB=391

size=$(docker image inspect optimized-app:latest --format='{{.Size}}' 2> /dev/null)
if [ -z "$size" ]; then
  echo "❌ Image 'optimized-app:latest' does not exist"
  exit 1
fi
size_mb=$(( size / 1000000 ))
if (( size_mb * 2 >= ORIGINAL_MB )); then
  echo "❌ Image is ${size_mb}MB, expected less than half of the original ${ORIGINAL_MB}MB"
  exit 1
fi

# A small image is only useful when the app still runs
container=$(docker run -d optimized-app:latest 2> /dev/null)
trap 'docker rm -f "$container" &> /dev/null' EXIT
address=$(docker inspect "$container" --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' 2> /dev/null)
for _ in {1..10}; do
  if [ -n "$address" ] && curl -s --max-time 2 "http://$address:3000/" | grep -q "Hello from"; then
    echo "✅ Image is ${size_mb}MB instead of ${ORIGINAL_MB}MB, and the app works"
    exit 0
  fi
  sleep 1
done
echo "❌ The app in 'optimized-app:latest' does not answer on port 3000"
exit 1
