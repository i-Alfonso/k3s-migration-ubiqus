#!/usr/bin/env bash

##
## Start and build containers as deamon.
##

## Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh
### Docker Login on Gitlab Registry.

if [ x"${HASH_ENV}" != "local" ]; then 
	echo_green "Docker Login on $CI_REGISTRY"
	docker login -u $CI_REGISTRY_USER -p $CI_JOB_TOKEN $CI_REGISTRY
fi

echo_green "Docker Login on $CI_REGISTRY"
$dc up --build -d
