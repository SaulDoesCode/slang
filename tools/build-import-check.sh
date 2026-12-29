#!/bin/sh
set -eu
dir=${1:?pass the directory containing slangc}
exec sh "$(dirname "$0")/rebuild.sh" "$dir/slangc" "$dir" --imports-only
