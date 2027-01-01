#!/bin/bash
# The cable of line 1 is pulled out

. "$(dirname "$0")/lines.sh"
[ "$(line)" = line1 ] || { echo "The client does not use line 1, although it works"; exit 1; }
unplug
used=$(line)
[ "$used" = line2 ] || { echo "Without line 1, the client uses: $used"; exit 1; }
