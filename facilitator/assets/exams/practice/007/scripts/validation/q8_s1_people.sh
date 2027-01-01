#!/bin/bash
# Active people have an account, the others do not

. "$(dirname "$0")/people.sh"
play_ok team.yml
person amira /bin/bash design release
person jonas /bin/sh release
person mia /bin/bash
gone lena
play_ok team.yml
unchanged
