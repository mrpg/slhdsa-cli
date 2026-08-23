#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: verify.sh [-q] [-p PUBKEY] SIGFILE"
    echo "       verify.sh [-q] [-p PUBKEY] -s SIGFILE FILE"
    echo
    echo "Verify an SLH-DSA signature."
    echo
    echo "In the first form, FILE is derived by stripping .botansigh from SIGFILE."
    echo "In the second form, FILE is given explicitly, and either SIGFILE or"
    echo "FILE (but not both) may be \"-\" to read from stdin."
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

_tmpdir=$(mktemp -d)
trap 'rm -rf "$_tmpdir"' EXIT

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
        cat > "$_tmpdir/sig"
        SIGFILE="$_tmpdir/sig"
    fi
    if [ "$FILE" = "-" ]; then
        cat > "$_tmpdir/input"
        FILE="$_tmpdir/input"
    fi
else
    # Original form: verify.sh SIGFILE
    [ $# -eq 1 ] || { usage >&2; exit 2; }
    SIGFILE="$1"
    [[ "$SIGFILE" == *.botansigh ]] || { echo "verify.sh: expected a .botansigh file" >&2; exit 2; }
    FILE="${SIGFILE%.botansigh}"
fi

# Botan verify does not use exit codes; check stdout instead.
# --hash="" required: SLH-DSA signs the raw message (no external pre-hash)
RESULT=$(botan verify --hash="" "$pubkey" "$FILE" "$SIGFILE") || exit 2

if [ "$RESULT" != "Signature is valid" ]; then
    [ "$quiet" -eq 0 ] && echo "Signature INVALID" >&2
    exit 1
fi
