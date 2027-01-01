#!/bin/bash
# Ports

. "$(dirname "$0")/values.sh"
message='The port must be from 1024 to 65535.'
refused 1023 prod "$message"
refused 65536 prod "$message"
refused 0 dev "$message"
accepted 1024 prod
accepted 65535 dev
