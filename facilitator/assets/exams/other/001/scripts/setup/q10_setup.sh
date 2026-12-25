#!/bin/bash
# Setup script for Question 10: Container resource limits

# Remove any existing container with the same name
docker rm -f limited-resources &> /dev/null

# The task uses an image with the name "stress", which does not exist on Docker Hub
mkdir -p /tmp/exam/q10
cat > /tmp/exam/q10/Dockerfile << EOF
FROM alpine:latest
RUN apk add --no-cache stress-ng
ENTRYPOINT ["stress-ng"]
EOF
docker build -t stress:latest /tmp/exam/q10

echo "Setup for Question 10 complete."
exit 0 