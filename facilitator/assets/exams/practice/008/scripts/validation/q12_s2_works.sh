#!/bin/bash
# The project works with the passphrase, and only with it

. "$(dirname "$0")/project.sh"
cmp -s /tmp/exam/shop/database.conf "$original/database.conf" || fail "The database has a new password"
grep -q '"encrypted_data"' terraform.tfstate 2> /dev/null || fail "The state is not encrypted"
TF_VAR_passphrase='another-wrong-passphrase' tofu state list > /dev/null 2>&1 && fail "The state can be read with a wrong passphrase"
TF_VAR_passphrase=$(cat /tmp/exam/passphrase); export TF_VAR_passphrase
tofu state list 2> /dev/null | grep -q random_password.database || fail "The state cannot be read with the passphrase in the variable passphrase"
clean_plan
tofu plan -no-color -out=new.tfplan > /dev/null 2>&1
[ -s new.tfplan ] || fail "tofu plan -out does not work"
python3 -m zipfile -l new.tfplan > /dev/null 2>&1 && fail "Plan files are not encrypted"
exit 0
