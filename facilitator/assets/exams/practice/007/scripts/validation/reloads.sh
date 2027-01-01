#!/bin/bash
# State of nginx: process ID of the main program, and how often it has loaded its configuration

. "$(dirname "$0")/project.sh"
main() { docker exec web1 pgrep -o -x nginx; }
reloads() { sleep 0.5; docker exec web1 grep -c 'SIGHUP' /var/log/nginx/error.log; }
page() { docker exec web1 curl -si --max-time 3 http://localhost | tr -d '\r'; }
