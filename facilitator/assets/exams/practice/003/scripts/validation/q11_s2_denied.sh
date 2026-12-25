#!/bin/bash
# web cannot read or list other Secrets

can() { kubectl auth can-i "$@" -n apps --as=system:serviceaccount:apps:web > /dev/null 2>&1; }
can get secret/web-tls || exit 1
can get secret/root-password && exit 1
can list secrets && exit 1
can watch secrets && exit 1
can delete secret/web-tls && exit 1
exit 0
