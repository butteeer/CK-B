#!/bin/bash
# Validate script for Question 16, Step 2: Check if the command file is complete

exec python3 "$(dirname "$0")/q16_commands.py" commands
