#!/usr/bin/env bash

##
## Remove the current environment containers.
##

## Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

$dc down
