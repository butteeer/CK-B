#!/bin/bash
# The passwords are only there in encrypted form

cd /tmp/exam/ansible || exit 1
if grep -rqE 'Tulip-and-River-9|Seven-Lamps-4' . ; then echo "A password is still readable: $(grep -rlE 'Tulip-and-River-9|Seven-Lamps-4' . | head -1)"; exit 1; fi
grep -rq 'practice-vault-key-58' . && { echo "The password of the vault is in the project"; exit 1; }
for pair in db_password=Tulip-and-River-9 mail_password=Seven-Lamps-4; do
  ANSIBLE_VAULT_PASSWORD_FILE=/tmp/exam/vault-password ansible localhost -m debug -a "var=${pair%%=*}" 2> /dev/null | grep -q "\"${pair#*=}\"" || { echo "${pair%%=*} cannot be decrypted with the password in the file"; exit 1; }
done
