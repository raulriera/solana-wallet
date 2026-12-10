#!/bin/sh
set -eu

tag="${CI_TAG:?}"
version="${tag#v}"
printf '%s\n' "$version" | grep -Eqx '[0-9]+\.[0-9]+\.[0-9]+'
printf 'MARKETING_VERSION = %s\n' "$version" >> "$CI_PRIMARY_REPOSITORY_PATH/Configuration/Shared.xcconfig"
