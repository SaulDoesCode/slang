#!/bin/sh
# Run the Slang source builder and publish completed executables.
set -eu
seed=${1:?pass an executable slangc}
dir=${2:?pass an output directory}
case "$seed" in /*) ;; *) seed="$PWD/$seed" ;; esac
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
cd "$(dirname "$0")/.."
work=$(mktemp -d "$dir/.rebuild.XXXXXX")
trap 'rm -f "$work/package" "$work/slangc.s" "$work/slangc" "$work/check.s" "$work/check-imports"; rmdir "$work"' EXIT

"$seed" < tools/package.s > "$work/package"
chmod +x "$work/package"
if [ "${3-}" != --imports-only ]; then
    "$work/package" < tools/compiler.sources > "$work/slangc.s"
    "$seed" < "$work/slangc.s" > "$work/slangc"
    chmod +x "$work/slangc"
    seed="$work/slangc"
fi
"$work/package" < tools/imports.sources > "$work/check.s"
"$seed" < "$work/check.s" > "$work/check-imports"
chmod +x "$work/check-imports"
if [ -f "$work/slangc.s" ]; then
    mv "$work/slangc.s" "$dir/slangc.s"
    mv "$work/slangc" "$dir/slangc"
fi
mv "$work/check-imports" "$dir/check-imports"
