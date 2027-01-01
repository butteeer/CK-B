#!/bin/bash
# The settings of the running containers

. "$(dirname "$0")/project.sh"
docker ps -q --no-trunc --filter name=shop- | sort | cmp -s - "$original/containers" || fail "The containers are not the same as before"
[ "$(docker inspect -f '{{.HostConfig.CpuShares}} {{.HostConfig.RestartPolicy.Name}}' shop-web)" = '1024 always' ] || fail "shop-web does not have the right settings"
[ "$(docker inspect -f '{{.HostConfig.CpuShares}} {{.HostConfig.RestartPolicy.Name}}' shop-cache)" = '512 always' ] || fail "shop-cache does not have the right settings"
