# 111: an empty host name skips host name verification

Issue #111. Branch `patch/111-openssl-empty-hostname`. Files: `racket/collects/openssl/mzssl.rkt`, `private/ffi.rkt`.

## Problem

With host name verification on, a connection with `#:hostname ""` was accepted without a check of the name, and `"good.example\0.evil.example"` was checked as `good.example`. OpenSSL takes an empty name to mean no check, and a C string ends
at the first nul character. A program that takes host names from outside, such as from a URL, could end up on a connection that is not verified.

## Patch

When verification of the name is on, an empty name or one with a nul character is refused before the connection starts. A failure to set the name in OpenSSL is an error now too.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-111.rkt` | 5 of 15 checks fail | all 15 pass |
| `tests/openssl/test-verify-hostname.rkt` in Racket's suite, new file | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-111.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| connect, name verified, ms | 2.25 (2.18 to 2.32) | 2.27 (2.23 to 2.38) | +1.3% |
| connect, name not verified, ms | 2.22 (2.15 to 2.34) | 2.27 (2.19 to 2.37) | +2.3% |

No measurable cost.

## Alternatives and tradeoffs

- **Pass the length of the name to OpenSSL** with another function. It handles the nul character and leaves the empty name.
- **Check the whole syntax of the name.** More to get wrong, and other bad names already fail to match a certificate.
- **Tradeoff:** none. Without verification, any name still works as before.

## Not tested

macOS, Windows, and Racket BC.
