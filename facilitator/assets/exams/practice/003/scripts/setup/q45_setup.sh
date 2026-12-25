#!/bin/bash
# Question 45: Issue a certificate for several names

mkdir -p /tmp/exam/ca
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -keyout /tmp/exam/ca/ca.key -out /tmp/exam/ca/ca.crt -subj '/O=Lindqvist Tools/CN=Lindqvist Internal CA' 2> /dev/null
kubectl create namespace office
