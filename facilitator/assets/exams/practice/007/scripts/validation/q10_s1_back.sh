#!/bin/bash
# After a failure, the version from before is used again

. "$(dirname "$0")/deploy.sh"
start_with 1.0; deploy 2.0
[ "$(used)" = 'Shop 1.0' ] || { echo "1.0 was used, and after the failed update to 2.0: $(used)"; exit 1; }
start_with 2.1; deploy 3.0
[ "$(used)" = 'Shop 2.1' ] || { echo "2.1 was used, and after the failed update to 3.0: $(used)"; exit 1; }
