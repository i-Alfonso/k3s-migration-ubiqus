#!/usr/bin/env bash

##
## Script to perform quick config export.
##

## Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

./env/scripts/dc-drush.sh config-export --destination=$CONFIG_FOLDER -y
