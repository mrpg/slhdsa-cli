#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: sign.sh [-f] [-k PASS_NAME] [-o OUTPUT] FILE"
    echo
    echo "Sign FILE with the SLH-DSA private key stored in pass(1)."
    echo "FILE may be \"-\" to read from stdin."
    echo
    echo "  -k PASS_NAME  pass(1) entry for the private key (default: slhdsa/private)"
    echo "  -o OUTPUT     Signature output file (default: FILE.botansigh;"
    echo "                stdout when FILE is \"-\"; use \"-\" for stdout)"
    echo "  -f            Force: overwrite existing signature file"
    echo "  -h            Show this help"
}

force=0
output=""
pass_name="slhdsa/private"
while getopts hfk:o: opt; do
    case $opt in
        h) usage; exit 0 ;;
        f) force=1 ;;
        k) pass_name="$OPTARG" ;;
        o) output="$OPTARG" ;;
        ?) usage >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

[ $# -eq 1 ] || { usage >&2; exit 2; }
FILE="$1"

umask 077
_tmpdir=$(mktemp -d)
trap 'rm -rf "$_tmpdir"' EXIT

if [ "$FILE" = "-" ]; then
    cat > "$_tmpdir/stdin_input"
    FILE="$_tmpdir/stdin_input"
    : "${output:=-}"
else
    : "${output:=${FILE}.botansigh}"
fi

if [ "$output" != "-" ] && [ "$force" -eq 0 ] && [ -e "$output" ]; then
    echo "sign.sh: $output already exists (use -f to overwrite)" >&2
    exit 1
fi

pass show "$pass_name" > "$_tmpdir/private.pem"

# Restore default umask so the signature file gets normal permissions
umask 022

# --hash="" required: SLH-DSA signs the raw message (no external pre-hash)
if [ "$output" = "-" ]; then
    botan sign --hash="" "$_tmpdir/private.pem" "$FILE" --output="$_tmpdir/sig_out"
    cat "$_tmpdir/sig_out"
else
    botan sign --hash="" "$_tmpdir/private.pem" "$FILE" --output="$output"
fi
