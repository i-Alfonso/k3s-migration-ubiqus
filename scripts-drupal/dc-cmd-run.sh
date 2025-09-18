#!/usr/bin/env bash

##
## Define the general variables to create a dc_cmd command an
## interact with the container running commands inside.
##

## Helpers.
RED="\033[0;31m"
GREEN="\033[0;32m"
ORANGE="\033[0;33m"
NC="\033[0m" # No Color

REVERSE_PROXY=nginx-proxy-$PROJECT_NAME
NETWORK_SERVICE_TIER=service-tier-$PROJECT_NAME
HOST_UID=$(id -u)

### Helper functions
echo_green () {
  echo -e "\n\n $GREEN ==> $1 $NC \n\n"
}

echo_red () {
  echo -e "\n\n $RED ==> $1 $NC \n\n"
}

echo_orange () {
  echo -e "\n\n $ORANGE ==> $1 $NC \n\n"
}

### Load Env Vars.
if [ ! -f "$FILE_ENV" ]; then
  FILE_ENV=.env
fi

echo_green "$FILE_ENV file found, loading vars."
export $(egrep -v '^#' $FILE_ENV | xargs)

dc="docker compose -f $COMPOSE_FILE"
dc_cmd="$dc exec --env HOST_UID=$HOST_UID $SERVICE"

