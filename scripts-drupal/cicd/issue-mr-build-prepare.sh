#!/usr/bin/env bash

## issue-mr build feature-branch-environment

echo "======== STARTING BUILD PREPARATION ========"
## Verify directory and content.
pwd; ls -la

## Predefiened env vars.
export FILE_ENV_PER_ENV=/home/gitlab-runner/dockervolumes/ubiqus.me/feature-shared/feature-shared.env
export FILE_ENV=.env
cp $FILE_ENV_PER_ENV $FILE_ENV
source ./env/scripts/dc-cmd-run.sh


## Prepare docker-compose servise for INSTANCE
export DOMAIN=$PROJECT_NAME.$DOMAIN
export GITFLOW_FEATURE_BRANCH=$(echo $CI_MERGE_REQUEST_SOURCE_BRANCH_NAME | cut -d'/' -f 1)
export GITFLOW_DOMAIN=$GITFLOW_FEATURE_BRANCH.$DOMAIN

export DOCKER_COMPOSE_SERVICE=dashboard-issue-mr
export DOCKER_COMPOSE_SERVICE_ISSUE_MR=$DOCKER_COMPOSE_SERVICE-$GITFLOW_FEATURE_BRANCH
export ISSUE_MR_DC_NAME=s/$DOCKER_COMPOSE_SERVICE/$DOCKER_COMPOSE_SERVICE_ISSUE_MR/g 
sed -i $ISSUE_MR_DC_NAME $COMPOSE_FILE

## Set the environmental variables for containers.
echo "DOMAIN=$DOMAIN" >> $FILE_ENV
echo "GITFLOW_FEATURE_BRANCH=$GITFLOW_FEATURE_BRANCH" > $FILE_ENV
echo "DOMAINS_ALLOWED=$GITFLOW_DOMAIN" >> $FILE_ENV
echo "HASH_VERSION=$GITFLOW_FEATURE_BRANCH" >> $FILE_ENV


## Build containers and review.
echo "======== Docker Compose File ========"
cat $COMPOSE_FILE
echo "======== Env Vars ========"
cat $FILE_ENV

echo "======== END BUILD PREPARATION ========"
