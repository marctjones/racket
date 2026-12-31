# 16: udp-send: a datagram that is too big is cut in half and sent

Issue #16. Branch `patch/16-datagram-too-big`. Files: `racket/src/rktio/rktio_network.c`.

## Problem

`udp-send` and `udp-send-to` with a message that is too big sent half of it. The receiver got a 35,000 byte datagram that looked whole, and the sender got an unrelated error about `string-append`.

When the system says that a message is too long, `do_socket_write` halves the length and tries again. For TCP that is right, because a stream has no message boundaries. A datagram must arrive whole or not at all.

## Patch

The write isn't tried again for a UDP socket. The caller gets the system's error, "Message too long", as `exn:fail:network:errno`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-16.rkt` | 8 of 11 checks fail | all 11 pass |
| `racket/udp.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-16.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| udp-send-to, 100 bytes, us | 68 (66.3 to 71.8) | 67.9 (66.5 to 72.9) | -0.2% |
| 4,096 bytes over TCP, ns | 3,102 (3,067 to 3,166) | 3,177 (3,121 to 3,228) | +2.4% |

No measurable change.

## Alternatives and tradeoffs

- **Split only when the socket is a TCP socket, in the callers.** The same effect with more changes: three functions call `do_socket_write`.
- **Tradeoff:** a program that sent too much and ignored the error now sends nothing. Before, it sent wrong data.
- The error message that failed on `string-append` is fixed by the patch for 15. It can't be reached this way any more.

## Not tested

macOS, Windows, and Racket BC. With `udp-send-to-evt` the error also needs the patch for 15: without it, an error in a send event leaves a lock held and ends the process. The test leaves that case out.
