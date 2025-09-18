#!/usr/bin/env bash

##
## Script to import db inside the container, the main callback to use outside
## is dc-import-db.sh
##

DB_NAME_FILE=$PROJECT_NAME.sql.gz
DB_FILE=$BASE_PATH/$DB_BACKUP_FOLDER/$DB_NAME_FILE

pv $DB_FILE | gunzip | mysql --user=$DB_USER --password=$DB_PASS --database=$DB_NAME --host=$DB_HOST --port=$DB_PORT
