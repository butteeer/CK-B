#!/bin/bash
# Validate script for Question 15, Step 1: Check if the Dockerfile caches the dependencies and has few layers

python3 - /tmp/exam/q15/Dockerfile << 'EOF'
import json, posixpath, re, sys
from fnmatch import fnmatch

def fail(message):
    print('❌ ' + message)
    sys.exit(1)

try:
    text = open(sys.argv[1]).read()
except OSError:
    fail('Dockerfile does not exist at ' + sys.argv[1])

# One entry per instruction: without comments, and with continued lines joined
lines = [line for line in text.splitlines() if not line.lstrip().startswith('#')]
instructions = re.sub(r'\\[ \t]*\n', ' ', '\n'.join(lines)).splitlines()
stages = []
for line in filter(None, map(str.strip, instructions)):
    name, _, value = line.partition(' ')
    if name.upper() == 'FROM':
        stages.append([])
    elif stages:
        stages[-1].append((name.upper(), value.strip()))
if not stages:
    fail('Dockerfile has no FROM instruction')

def copied(value):
    """What COPY or ADD takes from the build context"""
    if re.search(r'(^|\s)--from=', value):
        return []
    value = re.sub(r'^(--\S+\s+)+', '', value)
    try:
        parts = json.loads(value) if value.startswith('[') else value.split()
    except ValueError:
        parts = value.split()
    return parts[:-1]

MANIFESTS = ('package.json', 'package-lock.json', 'npm-shrinkwrap.json', 'yarn.lock', 'pnpm-lock.yaml', '.npmrc', '.yarnrc')
def is_manifest(source):
    # Also patterns like package*.json and yarn.lock*, but not those that match everything
    name = posixpath.basename(source)
    return name.strip('*?.') != '' and any(fnmatch(manifest, name) for manifest in MANIFESTS)

INSTALL = re.compile(r'\b(npm\s+(-\S+\s+)*(ci|i|install)|pnpm\s+(i|install)|yarn(\s+install)?(?=\s*($|&|;|-)))\b(?P<rest>[^&;|]*)')
def installs_dependencies(command):
    return any(not re.search(r'(^|\s)(-g|--global)\b', match['rest'] + ' ' + match[0]) for match in INSTALL.finditer(command))

found = False
for stage in stages:
    sources = []
    for name, value in stage:
        if name in ('COPY', 'ADD'):
            sources += copied(value)
        elif name == 'RUN' and installs_dependencies(value):
            found = True
            if not any(is_manifest(source) and fnmatch('package.json', posixpath.basename(source)) for source in sources):
                fail('package.json is not copied before the dependencies are installed')
            if not all(map(is_manifest, sources)):
                fail('Other files are copied before the dependencies are installed, so every change installs them again')
if not found:
    fail('Dockerfile does not install the dependencies of the app')

layers = sum(name in ('RUN', 'COPY', 'ADD') for name, _ in stages[-1])
if layers > 3:
    fail('The final stage has %d RUN, COPY and ADD instructions, expected at most 3' % layers)
print('✅ Dockerfile caches the dependencies and has few layers')
EOF
