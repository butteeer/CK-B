#!/bin/bash
# Good versions are kept, and a failure is reported

. "$(dirname "$0")/deploy.sh"
start_with 1.0; deploy 2.1
[ $status = 0 ] && [ "$(used)" = 'Shop 2.1' ] || { echo "The update to 2.1 does not work"; exit 1; }
deploy 2.0
[ $status != 0 ] || { echo "The run looks successful, although the update failed"; exit 1; }
deploy 9.9
[ $status != 0 ] && [ "$(used)" = 'Shop 2.1' ] || { echo "After an update to the missing version 9.9, the shop shows: $(used)"; exit 1; }
