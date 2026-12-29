#!/bin/bash
# Validate script for Question 16, Step 1: Check if Docker Content Trust is enabled

exec python3 "$(dirname "$0")/q16_commands.py" enabled
