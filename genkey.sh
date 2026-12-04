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
private_pass_name=${private_pass_name%/}
store_dir=${PASSWORD_STORE_DIR:-$HOME/.password-store}
private_entry=$(realpath -m -- "$store_dir/$private_pass_name.gpg") || exit 2
public_entry=$(realpath -m -- "$store_dir/$public_pass_name.gpg") || exit 2

[ "$private_entry" != "$public_entry" ] || {
    echo "genkey.sh: private and public keys cannot use the same pass entry" >&2
    exit 2
}

# Serialize replacements of the two pass entries by this command.
exec {store_lock}<"$store_dir" || exit 2
flock -x "$store_lock" || exit 2

if [ "$force" -eq 0 ]; then
    if [ -e "$private_entry" ]; then
        echo "genkey.sh: key already exists in pass at $private_pass_name (use -f to replace)" >&2
        exit 1
    fi

    if [ -e "$public_entry" ]; then
        echo "genkey.sh: key already exists in pass at $public_pass_name (use -f to replace)" >&2
        exit 1
    fi
fi

public_exists=0

if [ -e "$public_entry" ]; then
    previous_public=$(pass show -- "$public_pass_name") || exit 2
    public_exists=1
fi

if [ -d "$pubkey_out" ]; then
    echo "genkey.sh: expected a public key file, got a directory: $pubkey_out" >&2
    exit 2
fi

umask 077
staged_public=$(mktemp -- "$(dirname -- "$pubkey_out")/.slhdsa-public.XXXXXXXX") || exit 2
trap 'rm -f -- "$staged_public"' EXIT

# Keep the generated key in memory and keep it out of a shell execution trace.
set +x
unset private_pem
private_pem=$(openssl genpkey -algorithm SLH-DSA-SHAKE-256s) || exit 2
printf '%s\n' "$private_pem" | openssl pkey -pubout -out "$staged_public" || exit 2
fingerprint=$(openssl pkey -pubin -in "$staged_public" -outform DER | openssl dgst -sha512 -c) || exit 2
fingerprint=${fingerprint##* }

pass_flags=(-m)
[ "$force" -eq 1 ] && pass_flags+=(-f)

restore_public() {
    if [ "$public_exists" -eq 1 ]; then
        printf '%s\n' "$previous_public" | pass insert -mf -- "$public_pass_name" || \
            echo "genkey.sh: could not restore the previous public key in pass" >&2
    else
        pass rm -f -- "$public_pass_name" || echo "genkey.sh: could not remove the staged public key from pass" >&2
    fi
}

if ! pass insert "${pass_flags[@]}" -- "$public_pass_name" < "$staged_public"; then
    if pass show -- "$public_pass_name" 2>/dev/null | cmp -s - "$staged_public"; then
        restore_public
    fi

    exit 2
fi

status=0

if ! printf '%s\n' "$private_pem" | pass insert "${pass_flags[@]}" -- "$private_pass_name"; then
    # A Git commit can fail after pass has already written the encrypted key.
    if pass show -- "$private_pass_name" 2>/dev/null | openssl pkey -pubout 2>/dev/null | cmp -s - "$staged_public"; then
        status=2
    else
        restore_public
        exit 2
    fi
fi

unset private_pem

mv -fT -- "$staged_public" "$pubkey_out" || exit 2
printf '%s: %s\n' "$pubkey_out" "${fingerprint^^}"
exit "$status"
