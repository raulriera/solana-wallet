#!/bin/sh
set -eu

if [ -d "${CI_APP_STORE_SIGNED_APP_PATH:-}" ]; then
    cd "$CI_PRIMARY_REPOSITORY_PATH"
    git fetch --no-tags --force origin "refs/tags/$CI_TAG:refs/tags/$CI_TAG"
    mkdir -p TestFlight
    git tag --list --format='%(contents)' "$CI_TAG" > TestFlight/WhatToTest.en-US.txt
fi
