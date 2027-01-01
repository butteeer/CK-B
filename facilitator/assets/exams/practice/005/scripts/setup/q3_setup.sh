#!/bin/bash
# Question 3: Follow a web request

mkdir -p /tmp/exam /opt/practice
cat > /opt/practice/shop.py <<'EOF'
import http.server

PAGES = {"/old": (301, "/shop"), "/shop": (302, "/shop/en/"), "/shop/en/": (200, None)}


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        status, target = PAGES.get(self.path, (404, None))
        self.send_response(status)
        if target:
            self.send_header("Location", target)
        # Only the last page has the right value
        self.send_header("X-Release", "2026.12.4" if status == 200 else "legacy")
        body = b"Welcome\n" if status == 200 else b""
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command == "GET":
            self.wfile.write(body)

    do_HEAD = do_GET

    def log_message(self, *args):
        pass


http.server.ThreadingHTTPServer(("127.0.0.1", 8088), Handler).serve_forever()
EOF
setsid nohup python3 /opt/practice/shop.py > /dev/null 2>&1 < /dev/null &
for _ in $(seq 50); do ss -ltn | grep -q ':8088 ' && break; sleep 0.1; done
