#!/bin/bash
# Question 7: Share requests between two servers

docker network create --subnet 10.71.0.0/24 shop > /dev/null
practice-machines start lb --network shop --ip 10.71.0.10 &
practice-machines start web1 --network shop --ip 10.71.0.11 &
practice-machines start web2 --network shop --ip 10.71.0.12 &
wait
for server in web1 web2; do
  docker exec -i "$server" tee /etc/nginx/sites-available/default > /dev/null <<EOF
server {
    listen 80;
    location / { return 200 "$server client=\$http_x_real_ip\n"; }
}
EOF
  docker exec "$server" nginx
done
docker exec lb nginx
