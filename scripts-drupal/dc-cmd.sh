#!/usr/bin/env bash

## An implementation of dc-cmd-run.sh definition.

## Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

$dc_cmd $@
