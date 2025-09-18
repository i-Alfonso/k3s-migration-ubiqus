#!/usr/bin/env bash

## issue-mr feature branch up

echo "======== Preparing Environment ========"

env/scripts/cicd/issue-mr-build-prepare.sh


## Review
echo "======== STATUS REVIEW ========"
docker ps
docker images
cat env/issue-mr.env
