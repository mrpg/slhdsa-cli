#!/usr/bin/env python3
"""Call the OpenSSL-backed verifier from Python."""

import argparse
import subprocess
import sys
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", help="the signed file")
    parser.add_argument("signature", help="a raw signature or a legacy .botansigh file")
    parser.add_argument("-p", "--pubkey", default="public.pem", help="trusted public key")
    args = parser.parse_args()

    verifier = Path(__file__).resolve().with_name("verify.sh")

    try:
        return subprocess.run(
            ["bash", str(verifier), "-p", args.pubkey, "-s", args.signature, "--", args.file],
            check=False,
        ).returncode
    except OSError as exc:
        print(f"verify.py: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
