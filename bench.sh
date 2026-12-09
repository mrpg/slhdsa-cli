#!/usr/bin/env bash
set -euo pipefail

# Time one SLH-DSA-SHAKE-256s key generation, signature, and verification
# with OpenSSL alone. The throwaway keys stay in shell variables and pipes.
# pkeyutl needs a regular file for the message, so the message and signature
# live in a tmpfs directory under /dev/shm.

alg=SLH-DSA-SHAKE-256s

workdir=$(mktemp -d -p /dev/shm slhdsa-bench.XXXXXXXX)
trap 'rm -rf -- "$workdir"' EXIT
printf 'hello world\n' > "$workdir/msg"

# Microseconds since the epoch, from bash's own clock.
usec() {
    local now=$EPOCHREALTIME
    echo "${now/[.,]/}"
}

report() {
    printf '%-7s %4d.%03d ms\n' "$1" "$(($2 / 1000))" "$(($2 % 1000))"
}

lap() {
    local now
    now=$(usec)
    report "$1" "$((now - t))"
    t=$now
}

start=$(usec)
t=$start

private_pem=$(openssl genpkey -algorithm "$alg")
public_pem=$(printf '%s\n' "$private_pem" | openssl pkey -pubout)
lap genkey

printf '%s\n' "$private_pem" |
    openssl pkeyutl -sign -inkey /dev/stdin -in "$workdir/msg" -out "$workdir/sig"
lap sign

printf '%s\n' "$public_pem" |
    openssl pkeyutl -verify -pubin -inkey /dev/stdin -in "$workdir/msg" \
        -sigfile "$workdir/sig" > /dev/null
lap verify

report total "$(($(usec) - start))"
