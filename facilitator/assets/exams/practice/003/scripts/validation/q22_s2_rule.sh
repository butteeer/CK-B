#!/bin/bash
# The rule reacts to the package managers in containers

rules=$(python3 - <<'EOF'
import re
text = open("/tmp/exam/falco/rules.yaml").read()
blocks = re.split(r"(?m)^- ", text)
rule = [b for b in blocks if re.match(r"rule: *[\"']?Package manager in container", b)]
names = [b for b in blocks if re.match(r"list: *package_managers", b)]
assert len(rule) == 1 and len(names) == 1
found = {w for w in re.findall(r"[a-z-]+", names[0].split("items:")[1].split("\n\n")[0]) if w.strip("-")}
assert found == {"apk", "apt", "apt-get", "dnf", "yum"}
condition = re.search(r"(?s)condition:(.*?)(?=\n  [a-z]+:|\Z)", rule[0]).group(1)
assert "spawned_process" in condition and re.search(r"\bcontainer\b", condition) and re.search(r"proc\.name in \( *package_managers *\)", condition)
assert " or " not in condition and " not " not in condition
print("ok")
EOF
) && [ "$rules" = ok ]
