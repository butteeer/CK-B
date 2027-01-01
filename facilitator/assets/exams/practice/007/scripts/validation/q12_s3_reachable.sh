#!/bin/bash
# Ansible can work in all of them

cd /tmp/exam/ansible || exit 1
found=$(timeout 40 ansible all -o -m ansible.builtin.command -a 'cat /etc/hostname' 2> /dev/null | grep -c 'rc=0')
[ "$found" = 3 ] || { echo "Ansible reaches $found of 3 containers"; exit 1; }
