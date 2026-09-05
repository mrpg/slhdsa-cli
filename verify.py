#!/usr/bin/env python3
"""Verify hello.txt.botansigh against hello.txt using slhdsa-2026.pem."""

import base64
import sys
from pathlib import Path

import botan3

here = Path(__file__).resolve().parent
pubkey_path = here / "pubkey.pem"
msg_path = here / "file.txt"
sig_path = here / "file.txt.botansigh"

pub = botan3.PublicKey.load(pubkey_path.read_text())
msg = msg_path.read_bytes()
sig = base64.b64decode(sig_path.read_bytes())

verifier = botan3.PKVerify(pub, "")
verifier.update(msg)

if verifier.check_signature(sig):
    print("Signature is valid")
else:
    print("Signature INVALID", file=sys.stderr)
    sys.exit(1)
