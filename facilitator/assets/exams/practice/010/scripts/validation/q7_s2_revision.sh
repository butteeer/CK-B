#!/bin/bash
# The file contains the revision of the snapshot

. "$(dirname "$0")/../vm.sh"
revision=$(on cp1 <<< 'etcdutl snapshot status /opt/backup/cluster.db -w json 2> /dev/null' | jq -r '.revision // empty')
[ -n "$revision" ] && [ "$(on cp1 <<< 'cat /opt/backup/revision.txt' | tr -d '[:space:]')" = "$revision" ]
