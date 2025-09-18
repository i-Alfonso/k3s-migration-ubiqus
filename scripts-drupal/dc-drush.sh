#!/usr/bin/env bash

## Import $dc_cmd command.
source ./env/scripts/dc-cmd-run.sh

drush=$BASE_PATH/vendor/bin/drush

$dc_cmd $drush --root=$ROOT --uri=http://${PROJECT_NAME}.${DOMAIN} $@
