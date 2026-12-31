#!/bin/sh
# Run the Slang source builder and publish completed executables.
set -eu
seed=${1:?pass an executable slangc}
dir=${2:?pass an output directory}
mode=${3:-"--scoped"}
case "$mode" in
    --scoped|--plain|--imports-only) ;;
    *) echo "expected --scoped, --plain or --imports-only" >&2; exit 2 ;;
esac
case "$seed" in /*) ;; *) seed="$PWD/$seed" ;; esac
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
cd "$(dirname "$0")/.."
work=$(mktemp -d "$dir/.rebuild.XXXXXX")
stages="check-imports"
if [ "$mode" != --imports-only ]; then
    stages="$stages scan operands loops"
fi
cleanup() {
    for tool in $stages package slang-build slangc first second; do
        rm -f "$work/$tool" "$work/$tool.s"
    done
    rmdir "$work"
}
trap cleanup EXIT

# An older seed only needs to compile ordinary source. Keep this
# route for the upgrade, source export and small imports-only install.
from_source() {
    "$work/package" < "tools/$1.sources" > "$work/$2.s"
    "$seed" < "$work/$2.s" > "$work/$2"
    chmod +x "$work/$2"
}

cat tools/package.s tools/source-output.s > "$work/package.s"
"$seed" < "$work/package.s" > "$work/package"
chmod +x "$work/package"
if [ "$mode" != --imports-only ]; then
    from_source compiler slangc
    seed="$work/slangc"
    if [ "$mode" = --scoped ]; then
        # An older seed can emit different instructions. Let the new
        # compiler regenerate itself before comparing successive images.
        "$seed" < "$work/slangc.s" > "$work/first"
        if ! cmp -s "$seed" "$work/first"; then
            chmod +x "$work/first"
            "$work/first" < "$work/slangc.s" > "$work/second"
            cmp "$work/first" "$work/second"
            mv "$work/first" "$seed"
        fi
    fi
fi
if [ "$mode" = --imports-only ]; then
    from_source imports check-imports
else
    from_source build slang-build
    if [ "$mode" = --scoped ]; then
        "$work/slang-build" < tools/compiler.sources > "$work/first"
        cmp "$work/slangc" "$work/first"
    fi
    for stage in $stages; do
        case "$stage" in
            check-imports) manifest=imports ;;
            *) manifest=$stage ;;
        esac
        "$work/slang-build" < "tools/$manifest.sources" > "$work/$stage"
        chmod +x "$work/$stage"
    done
fi

# All sources have compiled before any installed file changes.
if [ -f "$work/slangc.s" ]; then
    mv "$work/slangc.s" "$dir/slangc.s"
    mv "$work/slangc" "$dir/slangc"
    mv "$work/slang-build" "$dir/slang-build"
    mv "$work/package" "$dir/package"
fi
for stage in $stages; do
    mv "$work/$stage" "$dir/$stage"
done
