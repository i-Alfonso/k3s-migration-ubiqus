#!/usr/bin/env bash

##
## Whatch the log Access of apache inside the container.
##

## Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

$dc_cmd tail -f /var/log/apache2/${PROJECT_NAME}.${DOMAIN}.access.log
