#!/bin/sh
# Assemble the shared Slang reader with the installed vocabulary.
# Only the installed slangc performs compilation and linking.
set -eu
dir=${1:?pass the directory containing slangc and slangc.s}
bend=$(dirname "$0")/../core/src/bend
work=$(mktemp -d "$dir/.imports.XXXXXX")
trap 'rm -f "$work/check.s" "$work/image"; rmdir "$work"' EXIT
for part in spans operands module-spans utf8 bindings module-files; do
    cat "$bend/$part.s"
done > "$work/check.s"
cat "$(dirname "$0")/check-imports-native.s" >> "$work/check.s"
awk '
    /^[0-9]+ firstSlot#$/ { table = 1 }
    / fileBytes l$/ && table { exit }
    table { print }
    END { if (!table) exit 1 }
' "$dir/slangc.s" >> "$work/check.s"
echo 'checkGraph.' >> "$work/check.s"
"$dir/slangc" < "$work/check.s" > "$work/image"
chmod +x "$work/image"
mv "$work/image" "$dir/check-imports"
