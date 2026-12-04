#!/usr/bin/env bash
set -euo pipefail

# Check required binaries
for bin in openssl pass gpg; do
    command -v "$bin" >/dev/null 2>&1 || { echo "FAIL: $bin not found in \$PATH" >&2; exit 1; }
done

echo "PASS: all required binaries found"

# Check that genkey.sh has been run
PRIVATE_PASS_NAME="slhdsa/private"
PUBLIC_PASS_NAME="slhdsa/public"

pass show "$PRIVATE_PASS_NAME" >/dev/null 2>&1 || { echo "FAIL: no key in pass at $PRIVATE_PASS_NAME -- run genkey.sh first" >&2; exit 1; }
echo "PASS: SLH-DSA private key found in pass"

pass show "$PUBLIC_PASS_NAME" >/dev/null 2>&1 || { echo "FAIL: no key in pass at $PUBLIC_PASS_NAME -- run genkey.sh first" >&2; exit 1; }
test -f public.pem || { echo "FAIL: cannot find public.pem -- run genkey.sh first" >&2; exit 1; }
pass show "$PUBLIC_PASS_NAME" | cmp -s - public.pem || { echo "FAIL: public.pem does not match $PUBLIC_PASS_NAME in pass" >&2; exit 1; }
echo "PASS: public key found in pass and matches public.pem"

_tmpdir=$(mktemp -d)
trap 'rm -rf "$_tmpdir"' EXIT

# Work in an isolated temp dir; genkey.sh must have been run already
cp sign.sh verify.sh public.pem "$_tmpdir/"
cd "$_tmpdir"

# 1. Sign a file
echo "hello world" > msg.txt
bash sign.sh msg.txt
test -f msg.txt.slhdsa
test "$(wc -c < msg.txt.slhdsa)" -eq 29792
echo "PASS: sign produced a raw SHAKE-256s signature"

# 2. Verify valid signature
bash verify.sh msg.txt.slhdsa
bash verify.sh -s - msg.txt < msg.txt.slhdsa
echo "PASS: valid signature accepted"

# Existing .botansigh files contain the same signature in Base64.
openssl base64 -A -in msg.txt.slhdsa -out msg.txt.botansigh
bash verify.sh msg.txt.botansigh
bash verify.sh -s msg.txt.botansigh msg.txt
echo "PASS: legacy .botansigh signatures accepted in both verification forms"

: > empty.txt
bash sign.sh empty.txt
bash verify.sh empty.txt.slhdsa
echo "PASS: an empty message can be signed and verified"

# 3. Tampered file must fail verification
echo "tampered" > msg.txt
status=0
bash verify.sh -q msg.txt.slhdsa || status=$?

if [ "$status" -ne 1 ]; then
    echo "FAIL: tampered file returned status $status, expected 1"
    exit 1
fi

echo "PASS: tampered file rejected"

# 4. sign.sh with no argument must fail
if bash sign.sh 2>/dev/null; then
    echo "FAIL: sign.sh should fail without arguments"
    exit 1
fi
echo "PASS: sign.sh rejects missing argument"

# 5. verify.sh with no argument must fail
if bash verify.sh 2>/dev/null; then
    echo "FAIL: verify.sh should fail without arguments"
    exit 1
fi
echo "PASS: verify.sh rejects missing argument"

echo
echo "All tests passed."
