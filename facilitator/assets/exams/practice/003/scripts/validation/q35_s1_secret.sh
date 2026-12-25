#!/bin/bash
# The API key is nowhere in the image

docker image inspect status-page:2.0 > /dev/null 2>&1 || exit 1
docker save status-page:2.0 | python3 -c '
import gzip, sys, tarfile
key = open("/tmp/exam/.api-key", "rb").read().strip()
for member in (archive := tarfile.open(fileobj=sys.stdin.buffer, mode="r|")):
    if not member.isfile(): continue
    data = archive.extractfile(member).read()
    if data[:2] == b"\x1f\x8b": data = gzip.decompress(data)
    if key in data: sys.exit(1)
'
