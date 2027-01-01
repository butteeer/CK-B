#!/bin/bash
# Question 1: Find the clients behind the errors

practice-machines start server01
python3 - <<'EOF' | docker exec -i server01 tee /var/log/nginx/shop.log > /dev/null
import random

random.seed(7)
errors = {"203.0.113.41": 61, "198.51.100.7": 47, "203.0.113.118": 38, "198.51.100.93": 29, "203.0.113.9": 23, "198.51.100.140": 17}
clients = [f"198.51.100.{n}" for n in range(10, 30)] + [f"203.0.113.{n}" for n in range(60, 80)]
lines = [(ip, random.choice([500, 502, 503, 504])) for ip, times in errors.items() for _ in range(times)]
lines += [(ip, random.choice([500, 503])) for ip in clients[:12] for _ in range(random.randint(1, 6))]
lines += [(random.choice(clients), random.choice([200, 200, 200, 301, 304])) for _ in range(3000)]
# Many missing pages, and answers that are 500 bytes long
lines += [("198.51.100.200", 404)] * 260 + [("203.0.113.200", 200)] * 120
random.shuffle(lines)
for number, (ip, status) in enumerate(lines):
    size = 500 if ip == "203.0.113.200" else random.randint(180, 9000)
    path = random.choice(["/", "/cart", "/search?q=500", "/products/503", "/login"])
    print(f'{ip} - - [14/Dec/2026:{number // 3600 % 24:02}:{number // 60 % 60:02}:{number % 60:02} +0000] "GET {path} HTTP/1.1" {status} {size} "-" "Mozilla/5.0"')
EOF
