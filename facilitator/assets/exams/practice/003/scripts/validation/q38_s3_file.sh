#!/bin/bash
# Only the owner may use the file with the password

[ "$(stat -c %a /opt/practice/etc/mail.conf)" = 600 ] && sha256sum -c --status /tmp/exam/.mail-conf
