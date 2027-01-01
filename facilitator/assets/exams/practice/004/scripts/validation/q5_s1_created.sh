#!/bin/bash
# cron can read the whole command

python3 "$(dirname "$0")/cron.py" > /dev/null
