#!/usr/bin/env bash

##
## Set the permissions and ownership inside of the container.
##

# Import $dc_cmd command.
source ./env/scripts/dc-cmd-run.sh

echo -e "\n\n$GREEN====> PROD MODE $NC \n"
echo -e "$GREEN====> Settings permissions and ownership for configs, sites/*, settings.php, modules, themes, profiles, libraries... $NC \n"
$dc_cmd sh $BASE_PATH/./env/scripts/container/fix-permissions-prod.sh --drupal_path=$ROOT --drupal_user=root

if [ $HASH_ENV == "local" ]; then
    echo -e "\n\n$GREEN====> DEV MODE $NC \n"
    $dc_cmd sh $BASE_PATH/./env/scripts/container/set-ownership-permissions.sh
fi
