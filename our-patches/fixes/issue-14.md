# 14: tcp-connect from an address the machine does not have ends the process

Issue #14. Branch `patch/14-tcp-connect-bind`. Files: `racket/src/rktio/rktio_network.c`, `racket/src/io/network/tcp-connect.rkt`.

## Problem

`tcp-connect` can be told which local address to use. If the machine did not have it, the program got "invalid memory reference" instead of a network error, and the process ended at the next thread switch. Each try also left a socket open.

The C code did not record the error and did not close the socket. The Racket code then treated the error value as a connection, and passed it to C to be freed.

## Patch

The C code records the error and closes the socket. The Racket code frees only connections.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-14.rkt` | 4 of 4 checks fail | all 4 pass |
| `file.rktl` in Racket's suite, new cases | invalid memory reference | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-14.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| connect, accept and close, us | 115 (114 to 115) | 113 (112 to 116) | -1.3% |

No measurable cost. The changed branches run only on an error.

## Alternatives and tradeoffs

- **Try the next address,** as after a failed connection. The local address does not change, so it would fail again in most cases.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC. Racket BC shares the C code, but its own caller was not looked at.
