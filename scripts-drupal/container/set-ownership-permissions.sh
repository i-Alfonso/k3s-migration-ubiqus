#!/bin/bash

##
## Script to set permission inside the container, the main callback to use outside
## is dc-set-perm-owner.sh
##

SERVER_GROUP=www-data

echo "====> Settings ownership $HOST_UID:$HOST_UID to $ROOT/$CONFIG_FOLDER... \n"
chown $HOST_UID:$HOST_UID -R $ROOT/$CONFIG_FOLDER

echo "====> Settings ownership $HOST_UID:$HOST_UID to $BASE_PATH/$DB_BACKUP_FOLDER... \n"
chown $HOST_UID:$HOST_UID -R $BASE_PATH/$DB_BACKUP_FOLDER

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $BASE_PATH/vendor... \n"
chown $HOST_UID:$SERVER_GROUP $BASE_PATH/vendor

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT... \n"
chown $HOST_UID:$SERVER_GROUP $ROOT

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT/core... \n"
chown $HOST_UID:$SERVER_GROUP -R $ROOT/core

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT/modules... \n"
chown $HOST_UID:$SERVER_GROUP -R $ROOT/modules

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT/themes... \n"
chown $HOST_UID:$SERVER_GROUP -R $ROOT/themes

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT/profiles... \n"
chown $HOST_UID:$SERVER_GROUP -R $ROOT/profiles

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to $ROOT/libraries... \n"
chown $HOST_UID:$SERVER_GROUP -R $ROOT/libraries

echo "====> Settings owrnership $HOST_UID:$HOST_UID to $ROOT/themes/custom/*/node_modules... \n"
chown $HOST_UID:$HOST_UID -R $ROOT/themes/custom/*/node_modules

echo "====> Settings permissions 777 to $ROOT/themes/custom/*/node_modules... \n"
chmod 777 -R $ROOT/themes/custom/*/node_modules

echo "====> Settings owrnership $HOST_UID:$SERVER_GROUP to specific files under $ROOT and $ROOT/sites... \n"
chown $HOST_UID:$SERVER_GROUP $ROOT/.gitignore \
    $ROOT/sites \
    $ROOT/sites/.gitignore \
    $ROOT/sites/default/default.services.yml \
    $ROOT/sites/default/default.settings.php \
    $ROOT/sites/default/services.yml \
    $ROOT/sites/development.services.yml \
    $ROOT/sites/example.settings.local.php \
    $ROOT/sites/example.sites.php \
    $ROOT/sites/default \
    $ROOT/.csslintrc \
	$ROOT/.eslintignore \
	$ROOT/.eslintrc.json \
	$ROOT/.ht.router.php \
	$ROOT/.htaccess \
	$ROOT/autoload.php \
	$ROOT/index.php \
	$ROOT/robots-staging.txt \
	$ROOT/robots.txt \
	$ROOT/update.php \
	$ROOT/web.config

