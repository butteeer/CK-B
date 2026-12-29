#!/usr/bin/env python3
"""Read the commands in the file of Question 16 without running them.

Usage: q16_commands.py enabled|commands
"""
import re
import shlex
import sys

FILE = '/tmp/exam/q16/dct-commands.sh'
SWITCH = 'DOCKER_CONTENT_TRUST'
PASSPHRASES = ('DOCKER_CONTENT_TRUST_REPOSITORY_PASSPHRASE', 'DOCKER_CONTENT_TRUST_ROOT_PASSPHRASE')
REGISTRY = re.compile(r'(localhost|127\.0\.0\.1):5000/.+')
ALPINE = re.compile(r'((index\.)?docker\.io/)?(library/)?alpine(:latest)?')


def finish(ok, message):
    print(('✅ ' if ok else '❌ ') + message)
    sys.exit(0 if ok else 1)


def split_commands(text):
    """The commands as lists of words, with comments removed"""
    for line in re.sub(r'\\\n', ' ', text).splitlines():
        lexer = shlex.shlex(line, posix=True, punctuation_chars=';&|')
        lexer.whitespace_split = True
        words = []
        try:
            for word in lexer:
                if word and set(word) <= set(';&|'):
                    yield words
                    words = []
                else:
                    words.append(word)
        except ValueError:  # Part of a text over several lines
            continue
        yield words


def read_file():
    try:
        text = open(FILE, encoding='utf-8', errors='replace').read()
    except OSError:
        finish(False, 'File does not exist at ' + FILE)

    values, commands, was_enabled = {}, [], False
    expand = lambda word: re.sub(r'\$\{?(\w+)\}?', lambda m: values.get(m[1], m[0]), word)
    for words in split_commands(text):
        words = [expand(word) for word in words if word not in ('export', 'sudo', 'env', 'declare', '-x', '-E')]
        while words and re.match(r'\w+=', words[0]):
            name, _, value = words.pop(0).partition('=')
            values[name] = value
            was_enabled |= name == SWITCH and value in ('1', 'true')
        if words[:1] == ['read']:
            values[words[-1]] = 'typed in'
        if words[:1] == ['docker']:
            commands.append([word for word in words[1:] if word not in ('image', 'buildx')])
    return values, commands, was_enabled


def tags(command):
    """The names that docker build gives to the image"""
    for word, following in zip(command, command[1:] + ['']):
        if word in ('-t', '--tag'):
            yield following
        elif word.startswith('--tag='):
            yield word[len('--tag='):]


def main():
    values, commands, was_enabled = read_file()
    if sys.argv[1] == 'enabled':
        if not was_enabled:
            finish(False, 'The commands do not enable Docker Content Trust')
        if any('--disable-content-trust' in command or '--disable-content-trust=true' in command for command in commands):
            finish(False, 'A command turns Docker Content Trust off again')
        if values.get(SWITCH) not in ('1', 'true'):
            finish(False, 'Docker Content Trust is turned off again later in the file')
        finish(True, 'Docker Content Trust is enabled')

    if not any(command[:1] == ['pull'] and ALPINE.fullmatch(command[-1]) for command in commands):
        finish(False, 'No command pulls alpine:latest')
    if not any(values.get(name) for name in PASSPHRASES):
        finish(False, 'No passphrase for signing is configured')

    built, sent = set(), set()
    for command in commands:
        if command[:1] == ['build']:
            built.update(tags(command))
        elif command[:1] == ['tag'] and len(command) == 3 and command[1] in built:
            built.add(command[2])
        elif command[:1] == ['push'] or command[:2] == ['trust', 'sign']:
            sent.add(command[-1])
    if not built:
        finish(False, 'No command builds an image with a tag')
    if not any(REGISTRY.fullmatch(name) for name in built & sent):
        finish(False, 'The image that is built is not pushed to the registry at localhost:5000')
    finish(True, 'The file pulls alpine and builds, signs and pushes an image')


main()
