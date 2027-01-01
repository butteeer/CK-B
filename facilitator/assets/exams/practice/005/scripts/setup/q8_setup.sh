#!/bin/bash
# Question 8: Reach a server behind a jump host

docker network create --subnet 10.72.0.0/24 front > /dev/null
# Without an own address in this network, the terminal cannot reach it directly
docker network create --subnet 10.73.0.0/24 --internal -o com.docker.network.bridge.inhibit_ipv4=true inner > /dev/null
practice-machines start bastion --network front --ip 10.72.0.10
practice-machines start db01 --network inner --ip 10.73.0.20
docker network connect --ip 10.73.0.10 inner bastion
# This entry is the task
sed -i '/^Host db01$/,+2d' /etc/ssh/ssh_config.d/practice.conf
docker exec -d db01 bash -c 'while :; do echo "orders database on db01" | nc -l -N 127.0.0.1 5432; done'
