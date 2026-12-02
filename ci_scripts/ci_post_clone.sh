#!/bin/sh
set -eu

tag="${CI_TAG:?}"
version="${tag#v}"
config="$CI_PRIMARY_REPOSITORY_PATH/Configuration/App.xcconfig"

sed -i '' "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $version/" "$config"
grep -qx "MARKETING_VERSION = $version" "$config"
