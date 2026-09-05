# botan-slhdsa-signing

Simple post-quantum file signing with [SLH-DSA](https://csrc.nist.gov/pubs/fips/205/final), the standardized form of SPHINCS+, at NIST security level 5 via [Botan](https://botan.randombit.net/).

The private key is stored in [pass](https://www.passwordstore.org/), not on disk.
The public key is stored at `slhdsa/public` in `pass` and also written to
`public.pem` by default.

## Requirements

`botan`, `pass`, `gpg`. Run `pass init` if you haven't already.

## Usage

```sh
# Generate a keypair (once)
./genkey.sh

# Run tests (once)
./test.sh

# Sign a file
./sign.sh document.pdf

# Verify a signature
./verify.sh document.pdf.botansigh
```

`genkey.sh` refuses to run if either key already exists in `pass` (`-f` replaces
both). Distribute `public.pem` freely.

## Defaults

- **SLH-DSA-SHAKE-256s** — small-signature SHAKE variant at the highest security level (NIST level 5)
- Private key encrypted at rest via `pass`/GPG
- Temporary key material cleaned up automatically

## Options

Standard short options: they may be bundled, `--` ends them, `-h` prints help.

| Script      | Option    | Default            | Notes                                                              |
|-------------|-----------|--------------------|--------------------------------------------------------------------|
| `genkey.sh` | `-k NAME` | `slhdsa/private` | `pass` entry for the private key                                  |
| `genkey.sh` | `-o FILE` | `public.pem`       | public key output file                                             |
| `genkey.sh` | `-f`      | off                | replace an existing key in `pass`                                  |
| `sign.sh`   | `-k NAME` | `slhdsa/private` | `pass` entry for the private key                                  |
| `sign.sh`   | `-o FILE` | `FILE.botansigh`    | signature output; `-` means stdout (the default when signing `-`)  |
| `sign.sh`   | `-f`      | off                | overwrite an existing signature file                               |
| `verify.sh` | `-p FILE` | `public.pem`       | public key file                                                    |
| `verify.sh` | `-s FILE` | strip `.botansigh`  | signature file; requires the message file as the operand           |
| `verify.sh` | `-q`      | off                | quiet: no output, rely on the exit code                            |

The public key's `pass` entry is always `slhdsa/public`, including when a
custom private-key entry is selected with `genkey.sh -k`.

Good to know:

- `sign.sh -` signs stdin and writes the signature to stdout. With `verify.sh -s`, either the signature or the message (not both) may be `-` for stdin.
- Exit codes follow the `cmp`/`grep` convention: 0 success/valid, 1 invalid signature or refusal to overwrite, 2 usage or any other error.
- Without `-s`, `verify.sh` requires a `.botansigh` filename and verifies the file it names with that suffix stripped.

## Python example

`verify.py` demonstrates standalone signature verification using the `python3-botan` bindings (no `pass` or `gpg` needed). Make sure to adjust paths.

## License

CC0, see `LICENSE`.
