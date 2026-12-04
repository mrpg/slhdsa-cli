#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: verify.sh [-q] [-p PUBKEY] SIGFILE"
    echo "       verify.sh [-q] [-p PUBKEY] -s SIGFILE FILE"
    echo
    echo "Verify an SLH-DSA signature."
    echo
    echo "In the first form, FILE is derived by stripping .slhdsa or .botansigh from SIGFILE."
    echo "In the second form, FILE is given explicitly, and either SIGFILE or"
    echo "FILE (but not both) may be \"-\" to read from stdin."
    echo "Signatures are raw bytes. Legacy .botansigh files are decoded as Base64."
    echo
    echo "  -s SIGFILE  Signature file (use with explicit FILE argument)"
    echo "  -p PUBKEY   Public key file (default: public.pem)"
    echo "  -q          Quiet: suppress output, rely on exit code"
    echo "  -h          Show this help"
}

quiet=0
pubkey=""
sigfile_opt=""

while getopts hqs:p: opt; do
    case $opt in
        h) usage; exit 0 ;;
        q) quiet=1 ;;
        s) sigfile_opt="$OPTARG" ;;
        p) pubkey="$OPTARG" ;;
        ?) usage >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

: "${pubkey:=public.pem}"

_tmpdir=$(mktemp -d) || exit 2
trap 'rm -rf -- "$_tmpdir"' EXIT

if [ -n "$sigfile_opt" ]; then
    # -s form: verify.sh -s SIGFILE FILE
    SIGFILE="$sigfile_opt"
    [ $# -eq 1 ] || { usage >&2; exit 2; }
    FILE="$1"

    if [ "$SIGFILE" = "-" ] && [ "$FILE" = "-" ]; then
        echo "verify.sh: cannot read both signature and file from stdin" >&2
        exit 2
    fi

    if [ "$SIGFILE" = "-" ]; then
        cat > "$_tmpdir/sig" || exit 2
        SIGFILE="$_tmpdir/sig"
    fi

    if [ "$FILE" = "-" ]; then
        cat > "$_tmpdir/input" || exit 2
        FILE="$_tmpdir/input"
    fi
else
    [ $# -eq 1 ] || { usage >&2; exit 2; }
    SIGFILE="$1"

    case "$SIGFILE" in
        *.slhdsa|*.botansigh) FILE="${SIGFILE%.*}" ;;
        *) echo "verify.sh: expected a .slhdsa or .botansigh file, or use -s" >&2; exit 2 ;;
    esac
fi

for input in "$pubkey" "$FILE" "$SIGFILE"; do
    if [ ! -r "$input" ]; then
        [ "$quiet" -eq 1 ] || printf 'verify.sh: cannot read %s\n' "$input" >&2
        exit 2
    fi
done

if [[ "$SIGFILE" == *.botansigh ]]; then
    if ! tr -d ' \t\r\n' < "$SIGFILE" | base64 -d > "$_tmpdir/decoded" 2>/dev/null; then
        [ "$quiet" -eq 1 ] || printf 'verify.sh: invalid Base64 in %s\n' "$SIGFILE" >&2
        exit 2
    fi

    SIGFILE="$_tmpdir/decoded"
fi

message_options=()

if [ -f "$FILE" ] && [ ! -s "$FILE" ]; then
    # pkeyutl 3.5 needs a nonempty buffer. These two bytes are the Pure
    # SLH-DSA message prefix with an empty context and an empty message.
    printf '\000\000' > "$_tmpdir/empty-message" || exit 2
    FILE="$_tmpdir/empty-message"
    message_options=(-pkeyopt message-encoding:0)
fi

invalid_signature() {
    [ "$quiet" -eq 1 ] || echo "Signature INVALID" >&2
    exit 1
}

[ -s "$SIGFILE" ] || invalid_signature

if result=$(LC_ALL=C openssl pkeyutl -verify -pubin -inkey "$pubkey" \
    -in "$FILE" "${message_options[@]}" -sigfile "$SIGFILE" 2> "$_tmpdir/openssl.err"); then
    exit 0
fi

# pkeyutl uses exit 1 for both a verification failure and input errors.
if [ "$result" = "Signature Verification Failure" ] &&
    ! grep -Eq '^Error(: unable to determine file size| reading raw input data)' "$_tmpdir/openssl.err"; then
    invalid_signature
fi

[ "$quiet" -eq 1 ] || cat "$_tmpdir/openssl.err" >&2
exit 2
