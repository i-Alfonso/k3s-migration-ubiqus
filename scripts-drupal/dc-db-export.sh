#!/usr/bin/env bash

##
## Export the database into $DB_BACKUP_FOLDER.
##

# Import $dc_cmd command and variables.
source ./env/scripts/dc-cmd-run.sh

DB_FILENAME=$PROJECT_NAME-$HASH_ENV-$(date +%Y-%m-%dT%H-%M-%S).sql
DB_FILE_PATH=$BASE_PATH/$DB_BACKUP_FOLDER/$DB_FILENAME

./env/scripts/dc-drush.sh sql-dump --gzip \
    --result-file=$DB_FILE_PATH

$dc_cmd chown $HOST_UID:$HOST_UID $DB_FILE_PATH.gz
