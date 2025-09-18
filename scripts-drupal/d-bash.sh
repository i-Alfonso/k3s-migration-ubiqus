#!/usr/bin/env bash

##
## An intecative mode to use bash inside the WEB container
##

# Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

docker exec -it "${HASH_ENV}"_"$PROJECT_NAME"_$SERVICE bash
