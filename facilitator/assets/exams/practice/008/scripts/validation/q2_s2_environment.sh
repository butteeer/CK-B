#!/bin/bash
# Environments

. "$(dirname "$0")/values.sh"
message='The environment must be dev, test or prod.'
refused 8080 production "$message"
refused 8080 Prod "$message"
refused 8080 '' "$message"
for environment in dev test prod; do accepted 8080 $environment; done
