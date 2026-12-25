#!/bin/bash
# The program is stopped, and its file is deleted

listener=$(cat /tmp/exam/.listener) || exit 1
[ -z "$(ss -Hltn 'sport = :7070')" ] && [ ! -e "$listener" ] && [ "$(ls /opt/practice/lib | wc -l)" = 2 ]
