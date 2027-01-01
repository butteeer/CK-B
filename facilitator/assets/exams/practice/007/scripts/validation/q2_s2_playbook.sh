#!/bin/bash
# The playbook works without options

grep -rqE 'Tulip-and-River-9|Seven-Lamps-4' /tmp/exam/ansible && { echo "The passwords are not encrypted"; exit 1; }
unset ANSIBLE_VAULT_PASSWORD_FILE
. "$(dirname "$0")/project.sh"
rm -f /tmp/exam/shop/shop.conf
play_ok deploy.yml
[ "$(cat /tmp/exam/shop/shop.conf)" = 'shop:Tulip-and-River-9@db.shop.example mail:Seven-Lamps-4' ] || { echo "The playbook writes the wrong file"; exit 1; }
