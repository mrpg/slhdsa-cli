# SLH-DSA file signing with OpenSSL

Sign and verify files with SLH-DSA-SHAKE-256s, a NIST category 5 parameter
set for stateless hash-based signatures. [NIST FIPS 205](https://csrc.nist.gov/pubs/fips/205/final)

The private key is encrypted at rest in `pass`. Key generation and signing
handle the plaintext in memory and through pipes. The public key is stored at
`slhdsa/public` in `pass` and written to `public.pem` by default.
Existing SLH-DSA key entries work with OpenSSL. [Password Store](https://www.passwordstore.org/)

## Requirements

On Linux, install OpenSSL 3.5 or newer with SLH-DSA support. Key generation
and signing also require `pass` with GPG. Initialize the signing store with
`pass init KEY_ID` before generating a key. [OpenSSL SLH-DSA](https://docs.openssl.org/3.5/man7/EVP_PKEY-SLH-DSA/)

## Usage

```sh
# Generate a keypair (once)
./genkey.sh

# Run tests (once)
./test.sh

# Sign a file
./sign.sh document.pdf

# Verify a signature
./verify.sh document.pdf.slhdsa

# Verify a previously published Base64 signature with a trusted key
./verify.sh -p publisher.pem document.pdf.botansigh
```

`genkey.sh` refuses to run if either key already exists in `pass` (`-f` replaces
both). Distribute `public.pem` through a channel recipients already trust.

## Convert a legacy signature

`convert_legacy.sh` Base64-decodes the signature into a sibling `.slhdsa` file,
then removes the `.botansigh` file. It refuses to overwrite an existing output.
Use the trusted public key to verify the result.

```sh
./convert_legacy.sh document.pdf.botansigh
./verify.sh -p publisher.pem document.pdf.slhdsa
```

## Defaults

- **SLH-DSA-SHAKE-256s** with randomized signing and an empty context
- Raw detached signatures in `.slhdsa` files
- SHA-512 fingerprint over the DER-encoded public key

## Options

Standard short options: they may be bundled, `--` ends them, `-h` prints help.

| Script      | Option    | Default            | Notes                                                              |
|-------------|-----------|--------------------|--------------------------------------------------------------------|
| `genkey.sh` | `-k NAME` | `slhdsa/private` | `pass` entry for the private key                                  |
| `genkey.sh` | `-o FILE` | `public.pem`       | public key output file                                             |
| `genkey.sh` | `-f`      | off                | replace an existing key in `pass`                                  |
| `sign.sh`   | `-k NAME` | `slhdsa/private` | `pass` entry for the private key                                  |
| `sign.sh`   | `-o FILE` | `FILE.slhdsa`      | `-` writes raw bytes to stdout.                              |
| `sign.sh`   | `-f`      | off                | overwrite an existing signature file                               |
| `verify.sh` | `-p FILE` | `public.pem`       | public key file                                                    |
| `verify.sh` | `-s FILE` | strip signature suffix | signature file with the message file as the operand            |
| `verify.sh` | `-q`      | off                | quiet: no output, rely on the exit code                            |

The public key's `pass` entry is always `slhdsa/public`, including when a
custom private-key entry is selected with `genkey.sh -k`.

Good to know:

- `sign.sh -` signs stdin and writes a raw signature to stdout. With `verify.sh -s`, use `-` for either the signature or the message to read it from stdin.
- OpenSSL 3.5's `pkeyutl` command requires messages smaller than 2 GiB.
- Exit code 0 indicates success, 1 indicates an invalid signature or a refusal to overwrite, and 2 indicates a usage or operational error.
- With a signature as its only operand, `verify.sh` strips `.slhdsa` or `.botansigh` to find the message. The `.botansigh` suffix selects legacy Base64 decoding in either verification form. Use `-s` for a raw signature with a custom name, including an earlier `.sig` file.

## Python example

`verify.py` calls the same OpenSSL-backed verifier from Python's standard
library.

```sh
./verify.py -p publisher.pem document.pdf document.pdf.slhdsa
```

## License

CC0, see `LICENSE`.
