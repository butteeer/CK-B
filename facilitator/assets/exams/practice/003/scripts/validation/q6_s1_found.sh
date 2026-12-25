#!/bin/bash
# The account is found

[ "$(tr -d '[:space:]' < /tmp/exam/admin/account.txt)" = "reporter" ]
