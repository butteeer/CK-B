#!/bin/bash
# The lock ends after ten minutes, and a login in between starts the count again

. "$(dirname "$0")/pam.sh"
try sshd nnnnnn wrong wrong wrong wrong wrong 570 right
try sshd nnnnny wrong wrong wrong wrong wrong 630 right
try sshd nnnnynny wrong wrong wrong wrong right wrong wrong right
