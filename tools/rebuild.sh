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
    for tool in $stages package slangc first second; do
        rm -f "$work/$tool" "$work/$tool.s"
    done
    rmdir "$work"
}
trap cleanup EXIT

build() {
    {
        if [ "$1" = compiler ] && [ "$mode" = --scoped ]; then
            cat tools/core-prelude.s
        fi
        "$work/package" < "tools/$1.sources"
    } > "$work/$2.s"
    "$seed" < "$work/$2.s" > "$work/$2"
    chmod +x "$work/$2"
}

"$seed" < tools/package.s > "$work/package"
chmod +x "$work/package"
if [ "$mode" != --imports-only ]; then
    build compiler slangc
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
for stage in $stages; do
    case "$stage" in
        check-imports) build imports "$stage" ;;
        *) build "$stage" "$stage" ;;
    esac
done

# All sources have compiled before any installed file changes.
if [ -f "$work/slangc.s" ]; then
    mv "$work/slangc.s" "$dir/slangc.s"
    mv "$work/slangc" "$dir/slangc"
fi
for stage in $stages; do
    mv "$work/$stage" "$dir/$stage"
done
