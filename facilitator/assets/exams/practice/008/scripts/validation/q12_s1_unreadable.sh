#!/bin/bash
# The password cannot be read in any file of the project

. "$(dirname "$0")/project.sh"
[ -f terraform.tfstate ] || fail "terraform.tfstate is missing"
python3 - "$original/database.conf" <<'EOF'
import os, sys, zipfile
password = open(sys.argv[1], "rb").read().strip().split(b"=")[1]
passphrase = open("/tmp/exam/passphrase", "rb").read().strip()
for folder, _, files in os.walk("."):
    if folder.startswith("./.terraform/providers"): continue
    for name in files:
        path = os.path.join(folder, name)
        content = open(path, "rb").read()
        if passphrase in content: sys.exit(f"The passphrase is in {path[2:]}")
        if password in content: sys.exit(f"The password can be read in {path[2:]}")
        if zipfile.is_zipfile(path):
            with zipfile.ZipFile(path) as archive:
                if any(password in archive.read(n) for n in archive.namelist()): sys.exit(f"The password can be read in {path[2:]}, which is a ZIP file")
EOF
