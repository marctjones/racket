# 213: loading the system's certificates lost memory

Issue #213. Patch: branch `patch/213-certificate-memory` (`racket/collects/openssl/private/`). It starts at the branch for issue 91, because both change the same lines.

## Problem

To check a server's certificate, Racket on Windows and macOS copies the system's certificates into OpenSSL. OpenSSL counts the references to each. `X509_STORE_add_cert` adds a reference for the store, and the one that Racket got when it made the certificate was never given back. So the certificates stayed in memory after the connection was closed.

A program that makes a new secure context for each connection lost 3.4 MB every time on Windows.

## Patch

Call `X509_free` after `X509_STORE_add_cert`. The store keeps its own reference, so the certificate lives as long as the context.

## Tests, before and after

`our-patches/tests/issue-213.rkt` loads the certificates into 40 contexts, and lets go of each:

| Windows Server 2022, plain 9.4 and patched built on the same machine | Lost for each load |
|---|---|
| Racket CS, without the patch | 3,363 KB |
| Racket CS, with it | nothing (-78 KB) |
| Racket BC, without the patch | 3,376 KB |
| Racket BC, with it | nothing (-14 KB) |

macOS has the same fault, with 0.9 MB for each load measured in the issue. The patch covers macOS too, but it has not been measured there yet: the trial build had no usable OpenSSL library.

The branch has a test in Racket's own suite, `openssl/cert-memory.rkt`.

## Performance, before and after

Loading the certificates once, median: 26.5 ms without the patch and 26.9 ms with it. The spread between runs is as large.

## Alternatives and tradeoffs

- **One store for all contexts.** It would also save the 27 ms for each context. But contexts can be changed separately, and certificates that are added to the system later would be missed.
- **Letting the garbage collector release each certificate.** Not needed, because it's clear when Racket is done with one.

## Not tested

A certificate store with a certificate that OpenSSL refuses to add. By OpenSSL's rules the caller's reference stays the caller's then too, so the patch is right for that case.
