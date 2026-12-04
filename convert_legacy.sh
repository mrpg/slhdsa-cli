#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf 'Usage: convert_legacy.sh FILE.botansigh\n'
    printf 'Writes FILE.slhdsa, then removes FILE.botansigh.\n'
}

if [[ ${1:-} == -h || ${1:-} == --help ]]; then
    usage
    exit 0
fi

if [ "$#" -ne 1 ] || [[ $1 != *.botansigh ]]; then
    usage >&2
    exit 2
fi

input=$1
output=${input%.botansigh}.slhdsa
staged=$(mktemp -- "$(dirname -- "$output")/.slhdsa-convert.XXXXXXXX") || exit 2
trap 'rm -f -- "$staged"' EXIT

tr -d ' \t\r\n' < "$input" | base64 -d > "$staged" || exit 2

if [ ! -s "$staged" ]; then
    printf 'convert_legacy.sh: empty signature in %s\n' "$input" >&2
    exit 2
fi

chmod 0644 -- "$staged" || exit 2

if ! ln -T -- "$staged" "$output"; then
    if [ -e "$output" ] || [ -L "$output" ]; then
        exit 1
    fi

    exit 2
fi

rm -- "$input" || exit 2

printf '%s\n' "$output"
