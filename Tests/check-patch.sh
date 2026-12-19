#!/bin/bash
# Check the patch in a temporary index without modifying the target working tree.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "${1:?Expected the path to a Telegram-iOS checkout}"
base=4334a025cfdfcbf10ed5d98d5f07914797e7c19f
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GIT_INDEX_FILE="$work/index"
git read-tree "$base"
git apply --cached --check --whitespace=error "$root/changes.patch"
git apply --cached --whitespace=error "$root/changes.patch"
git diff --cached --check "$base"
git diff --cached --name-only --diff-filter=A "$base" > "$work/new"
(cd "$root/Sources" && find submodules -type f ! -name .DS_Store | LC_ALL=C sort) > "$work/sources"
LC_ALL=C sort -o "$work/new" "$work/new"
diff -u "$work/sources" "$work/new"
while IFS= read -r path; do
    git show ":$path" | cmp - "$root/Sources/$path"
done < "$work/new"
git diff --cached --name-only "$base" | while IFS= read -r path; do
    case "$path" in
        *.swift) git show ":$path" > "$work/input.swift"; xcrun swiftc -parse "$work/input.swift";;
    esac
done
git diff --cached --shortstat "$base"
