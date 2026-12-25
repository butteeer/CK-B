#!/bin/bash
# Question 35: Build an image without secrets

mkdir -p /tmp/exam/build/public && cd /tmp/exam/build
key=sk-$(openssl rand -hex 16); echo "$key" > /tmp/exam/.api-key
echo '<h1>All systems are running</h1>' > public/index.html
echo "API_KEY=$key" > .env
echo 'Remember to change the key next year' > notes.txt
cat > server.sh <<'EOF'
#!/bin/sh
# Shows the status page on port 8080
[ -n "$API_KEY" ] || echo "Warning: API_KEY is not set"
exec httpd -f -p 8080 -h /app/public
EOF
cat > Dockerfile <<EOF
FROM busybox:latest
ENV API_KEY=$key
WORKDIR /app
COPY . /app
EXPOSE 8080
CMD ["sh", "/app/server.sh"]
EOF
