#!/usr/bin/env bash

## Import $dc_cmd command.
source ./env/scripts/dc-cmd-run.sh

echo -e "\n\n $GREEN ====> Staring container... $NC \n\n"
./env/scripts/dc-env-start.sh

echo -e "\n\n $GREEN ====> Setting up permissions and owrnership...$NC \n\n"
./env/scripts/dc-set-perm-owner.sh

echo -e "\n\n $GREEN ====> Importing db...$NC \n\n"
./env/scripts/dc-db-import.sh

echo -e "\n\n $GREEN ====> Running pending updates... $NC \n\n"
./env/scripts/dc-drush.sh updb -y

echo -e "\n\n $GREEN ====> Importing configs from $CONFIG_FOLDER... $NC \n\n"
./env/scripts/dc-config-import.sh

echo -e "\n\n $GREEN ====> Clearing cache... $NC \n\n"
./env/scripts/dc-drush.sh cr
