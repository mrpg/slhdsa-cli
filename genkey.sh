#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "Usage: genkey.sh [-f] [-k PASS_NAME] [-o PUBKEY]"
    echo
    echo "Generate an SLH-DSA-SHAKE-256s keypair."
    echo "Private and public keys are stored in pass(1); the public key is also"
    echo "written to a file."
    echo
    echo "  -k PASS_NAME  pass(1) entry for the private key (default: slhdsa/private)"
    echo "  -o PUBKEY     Public key output file (default: public.pem)"
    echo "  -f            Force: replace existing keys in pass"
    echo "  -h            Show this help"
}

force=0
private_pass_name="slhdsa/private"
public_pass_name="slhdsa/public"
pubkey_out="public.pem"
while getopts hfk:o: opt; do
    case $opt in
        h) usage; exit 0 ;;
        f) force=1 ;;
        k) private_pass_name="$OPTARG" ;;
        o) pubkey_out="$OPTARG" ;;
        ?) usage >&2; exit 2 ;;
    esac
done
shift $((OPTIND - 1))

[ $# -eq 0 ] || { usage >&2; exit 2; }
[ "$private_pass_name" != "$public_pass_name" ] || {
    echo "genkey.sh: private and public keys cannot use the same pass entry" >&2
    exit 2
}

if [ "$force" -eq 0 ]; then
    for entry in "$private_pass_name" "$public_pass_name"; do
        if pass show "$entry" >/dev/null 2>&1; then
            echo "genkey.sh: key already exists in pass at $entry (use -f to replace)" >&2
            exit 1
        fi
    done
fi

umask 077
_tmpdir=$(mktemp -d)
trap 'rm -rf "$_tmpdir"' EXIT

botan keygen --algo=SLH-DSA --params=SLH-DSA-SHAKE-256s --output="$_tmpdir/private.pem"
botan pkcs8 --pub-out "$_tmpdir/private.pem" --output="$_tmpdir/public.pem"

pass_flags=(-m)
[ "$force" -eq 1 ] && pass_flags+=(-f)
pass insert "${pass_flags[@]}" "$private_pass_name" < "$_tmpdir/private.pem"
pass insert "${pass_flags[@]}" "$public_pass_name" < "$_tmpdir/public.pem"

cp "$_tmpdir/public.pem" "$pubkey_out"

botan fingerprint --algo=SHA-512 "$pubkey_out"
