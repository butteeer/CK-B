#!/bin/bash
# Line 1 is used whenever it works

. "$(dirname "$0")/lines.sh"
[ "$(line)" = line1 ] || { echo "The client does not use line 1, although it works"; exit 1; }
unplug
[ "$(line)" = line2 ] || { echo "The client does not use line 2, although line 1 is down"; exit 1; }
plug_in
[ "$(line)" = line1 ] || { echo "The client does not go back to line 1"; exit 1; }
