#!/bin/bash
# The Pod with the most warnings is found

grep -qxE '(pod/)?sorter-58c7[[:space:]]*' /tmp/exam/events/most.txt
