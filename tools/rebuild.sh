#!/bin/sh
# Run the Slang source builder and publish completed executables.
set -eu
seed=${1:?pass slangc or pass slang-build with --builder}
dir=${2:?pass an output directory}
mode=${3:-"--scoped"}
case "$mode" in
    --scoped|--builder|--plain|--imports-only) ;;
    *) echo "expected --scoped, --builder, --plain or --imports-only" >&2; exit 2 ;;
esac
case "$seed" in /*) ;; *) seed="$PWD/$seed" ;; esac
mkdir -p "$dir"
dir=$(cd "$dir" && pwd)
cd "$(dirname "$0")/.."
work=$(mktemp -d "$dir/.rebuild.XXXXXX")
stages="check-imports"
if [ "$mode" != --imports-only ]; then
    stages="$stages scan operands loops walk-plan walk-unit walk-weighted walk-refine"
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

from_manifest() {
    "$builder" < "tools/$1.sources" > "$work/$2"
    chmod +x "$work/$2"
}

# The incoming emitter can differ from the one in these sources.
# Install the first generation whose successor is byte-identical.
converge() {
    if ! cmp -s "$work/$1" "$work/first"; then
        chmod +x "$work/first"
        "$work/first" < "$2" > "$work/second"
        cmp "$work/first" "$work/second"
        mv "$work/first" "$work/$1"
    fi
}

builder="$work/slang-build"
if [ "$mode" = --builder ]; then
    "$seed" < tools/build.sources > "$builder"
    chmod +x "$builder"
    from_manifest build first
    converge slang-build tools/build.sources
    from_manifest compiler slangc
else
    cat tools/package.s tools/source-output.s > "$work/package.s"
    "$seed" < "$work/package.s" > "$work/package"
    chmod +x "$work/package"
    if [ "$mode" = --imports-only ]; then
        from_source imports check-imports
    else
        from_source compiler slangc
        seed="$work/slangc"
        if [ "$mode" = --scoped ]; then
            "$seed" < "$work/slangc.s" > "$work/first"
            converge slangc "$work/slangc.s"
        fi
        from_source build slang-build
        if [ "$mode" = --scoped ]; then
            "$builder" < tools/compiler.sources > "$work/first"
            cmp "$work/slangc" "$work/first"
        fi
    fi
fi

if [ "$mode" != --imports-only ]; then
    # Regenerate the exporter with the converged emitter too.
    from_manifest package package
    if [ "$mode" = --builder ]; then
        "$work/package" < tools/compiler.sources > "$work/slangc.s"
    fi
    for stage in $stages; do
        case "$stage" in
            check-imports) manifest=imports ;;
            *) manifest=$stage ;;
        esac
        from_manifest "$manifest" "$stage"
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
