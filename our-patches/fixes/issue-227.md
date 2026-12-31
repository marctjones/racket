# 227: another process could take a Windows server's connections

Issue #227. Patch: branch `patch/227-exclusive-listener` (`racket/src/rktio/rktio_network.c`).

## Problem

On Windows a second process could listen on the port of a Racket server and get its connections. There were two ways:

- **A listener with `reuse?` as `#t`.** Racket set `SO_REUSEADDR`. On Unix that only ignores connections that are still closing. On Windows it lets any other process that sets it too share the port at the same time. Racket's web server and many programs use `reuse?`.
- **A listener for all addresses, with any `reuse?`.** Another process could listen on the same port of `127.0.0.1`. Windows gives a connection to the more specific listener, so it took all local ones.

## Patch

Every TCP listener on Windows sets `SO_EXCLUSIVEADDRUSE`, and none sets `SO_REUSEADDR`. `reuse?` then has no effect there, and the reference for `tcp-listen` says so. UDP is left as it was, because sharing a port has uses there, such as multicast.

## Tests, before and after

`our-patches/tests/issue-227.rkt`. Windows Server 2022, plain 9.4 and patched built on the same machine, Racket CS and BC with the same results:

| Racket's listener | Other process, with `reuse?` | Without the patch | With it |
|---|---|---|---|
| `127.0.0.1`, `reuse?` `#f` | `127.0.0.1` | refused | refused |
| all addresses, `reuse?` `#f` | `127.0.0.1` | took 10 of 10 connections | refused |
| `127.0.0.1`, `reuse?` `#t` | `127.0.0.1` | could listen | refused |
| all addresses, `reuse?` `#t` | `127.0.0.1` | took 10 of 10 connections | refused |
| all addresses, `reuse?` `#t` | all addresses | could listen | refused |

A server must also be able to start again at once. It can: a new listener on the port of a closed one worked 60 of 60 times without the patch and with it. Accepted connections were still open, closed first by the server, or closed first by the client.

Before the patch was written, a script without Racket (Python) tried all combinations of the options on Windows Server 2022, Windows Server 2025 and Windows 11 ARM64. All three gave the same answers.

The branch has a test in Racket's own suite, `file.rktl`.

## Performance, before and after

Medians, Racket CS on Windows Server 2022:

| Operation | Without | With |
|---|---|---|
| Listen on 127.0.0.1 and close | 79.6 µs | 79.1 µs |
| Listen on all addresses and close | 143 µs | 146 µs |
| Connect, accept and close | 2.7 to 3.6 ms | 2.8 to 3.3 ms |

No difference that is larger than the spread between runs.

## Alternatives and tradeoffs

- **Dropping `SO_REUSEADDR` only.** Closes the first way and not the second.
- **`SO_EXCLUSIVEADDRUSE` only if `reuse?` is `#f`.** Microsoft's documentation says that an exclusive listener may not be replaceable while its old connections are active, which would be a reason for this. It didn't happen in any of the tests.
- **What changes for programs:** two processes that shared a port on purpose now get an error. A listener for all addresses is also refused when another program already listens on one address with that port. Before, it started and silently missed those connections.

## macOS

On macOS a listener for all addresses can lose its local connections in the same way, 10 of 10 in the test, with either `reuse?`. The patch is for Windows only and doesn't change that.

## Not tested

A process of another user, and Windows 10.
