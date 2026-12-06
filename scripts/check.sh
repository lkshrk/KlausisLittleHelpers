#!/usr/bin/env bash
# Usage: scripts/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" != "true" ]]; then
    echo "check.sh: not a git work tree; run it from a KlausisLittleHelpers checkout." >&2
    exit 1
fi

LUAC="${LUAC:-$(command -v luac5.1 || command -v luac)}"
failed=0
mapfile -t files < <(git ls-files --cached --others --exclude-standard -- '*.lua' ':!:Libs/**')
if [[ ${#files[@]} -eq 0 ]]; then
    echo "check.sh: no Lua files to compile; is this the addon checkout?" >&2
    exit 1
fi
mapfile -d '' -t textFiles < <(git ls-files --cached --others --exclude-standard -z -- '*.lua' '*.toc' '*.sh' '*.py' '*.md' '*.xml' ':!:Libs/**')
entries=$(bash scripts/externals.sh .pkgmeta)
while IFS=$'\t' read -r library _; do
    if [[ ! -d "$library" ]]; then
        echo "Libraries missing; run scripts/libs.sh first." >&2
        exit 1
    fi
done <<<"$entries"

for f in "${files[@]}"; do
    "$LUAC" -p "$f" || failed=1
done
echo "compile: ${#files[@]} files"

lua5.1 .tools/check-toc.lua KlausisLittleHelpers.toc || failed=1

scripts/test.sh || failed=1

if command -v luacheck >/dev/null; then
    luacheck --no-color -q . || failed=1
else
    if [[ -n "${CI:-}" ]]; then
        echo "luacheck not installed"
        failed=1
    else
        echo "luacheck not installed, skipped"
    fi
fi

if [[ ${#textFiles[@]} -gt 0 ]]; then
    status=0
    grep -nIP '[^\x00-\x7F]' -- "${textFiles[@]}" || status=$?
    if [[ $status -eq 0 ]]; then
        echo "non-ASCII characters found"
        failed=1
    elif [[ $status -ne 1 ]]; then
        echo "ASCII check failed" >&2
        failed=1
    fi
fi

exit "$failed"
