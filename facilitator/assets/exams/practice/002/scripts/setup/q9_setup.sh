#!/bin/bash
# Question 9: Give a new colleague access with a certificate

mkdir -p /tmp/exam/mira
openssl req -new -newkey rsa:2048 -nodes -keyout /tmp/exam/mira/mira.key -out /tmp/exam/mira/mira.csr -subj /CN=mira 2> /dev/null
kubectl create namespace team-a
