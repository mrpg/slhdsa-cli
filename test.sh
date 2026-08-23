#!/usr/bin/env bash
set -euo pipefail

# Check required binaries
for bin in botan pass gpg; do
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
test -f msg.txt.botansigh
test -s msg.txt.botansigh
echo "PASS: sign produced msg.txt.botansigh"

# 2. Verify valid signature
bash verify.sh msg.txt.botansigh
echo "PASS: valid signature accepted"

# 3. Tampered file must fail verification
echo "tampered" > msg.txt
if bash verify.sh msg.txt.botansigh 2>/dev/null; then
    echo "FAIL: tampered file was accepted"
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
