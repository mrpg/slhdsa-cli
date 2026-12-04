#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: sign.sh [-f] [-k PASS_NAME] [-o OUTPUT] FILE"
    echo
    echo "Sign FILE with the SLH-DSA private key stored in pass(1)."
    echo "FILE may be \"-\" to read from stdin."
    echo
    echo "  -k PASS_NAME  pass(1) entry for the private key (default: slhdsa/private)"
    echo "  -o OUTPUT     Signature output (default: FILE.slhdsa, or stdout for stdin)"
    echo "                Use \"-\" for raw bytes on stdout"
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

if [[ "$output" == *.botansigh ]]; then
    echo "sign.sh: use .slhdsa for new signatures" >&2
    exit 2
fi

umask 077
_tmpdir=$(mktemp -d) || exit 2
staged_output=""
trap 'rm -rf -- "$_tmpdir"; if [ -n "$staged_output" ]; then rm -f -- "$staged_output"; fi' EXIT

if [ "$FILE" = "-" ]; then
    cat > "$_tmpdir/stdin_input" || exit 2
    FILE="$_tmpdir/stdin_input"
    : "${output:=-}"
else
    : "${output:=${FILE}.slhdsa}"
fi

refuse_overwrite() {
    echo "sign.sh: $output already exists (use -f to overwrite)" >&2
    exit 1
}

if [ "$output" != "-" ] && [ "$force" -eq 0 ] && { [ -e "$output" ] || [ -L "$output" ]; }; then
    refuse_overwrite
fi

# Keep the decrypted PKCS#8 key in the pipe. SLH-DSA signs the message directly.
message_options=()

if [ -f "$FILE" ] && [ -r "$FILE" ] && [ ! -s "$FILE" ]; then
    # pkeyutl 3.5 rejects a zero-byte input. Supply Pure SLH-DSA's empty
    # context prefix and disable automatic prefixing for this empty message.
    printf '\000\000' > "$_tmpdir/empty-message" || exit 2
    FILE="$_tmpdir/empty-message"
    message_options=(-pkeyopt message-encoding:0)
fi

pass show -- "$pass_name" | openssl pkeyutl -sign -inkey /dev/stdin \
    -in "$FILE" "${message_options[@]}" -out "$_tmpdir/signature" || exit 2

if [ "$output" = "-" ]; then
    cat "$_tmpdir/signature" || exit 2
    exit 0
fi

staged_output=$(mktemp -- "$(dirname -- "$output")/.slhdsa-sign.XXXXXXXX") || exit 2
cat "$_tmpdir/signature" > "$staged_output" || exit 2
chmod 0644 -- "$staged_output" || exit 2

if [ "$force" -eq 1 ]; then
    mv -fT -- "$staged_output" "$output" || exit 2
elif ! ln -T -- "$staged_output" "$output"; then
    if [ -e "$output" ] || [ -L "$output" ]; then
        refuse_overwrite
    fi

    exit 2
fi
