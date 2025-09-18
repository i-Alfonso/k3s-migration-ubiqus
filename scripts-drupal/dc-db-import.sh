#!/usr/bin/env bash

##
## Import the db backup running the script inside the container.
##

# Import $dc_cmd command.
source ./env/scripts/dc-cmd-run.sh

$dc_cmd sh $BASE_PATH/./env/scripts/container/import-db.sh
