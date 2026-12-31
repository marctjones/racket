# 110: a failed OpenSSL operation breaks a read on another connection

Issue #110. Branch `patch/110-openssl-error-queue`. Files: `racket/collects/openssl/mzssl.rkt`, `private/ffi.rkt`.

## Problem

OpenSSL puts errors in a queue, one for each system thread, until someone reads them. Racket took one error from the queue after a failure, or none where failures are ignored. The next read or write of any TLS connection then found the leftovers and raised "SSL read failed", with a
message about the other operation. A server could lose a good connection because a certificate file was missing elsewhere.

## Patch

The queue is cleared before each operation on a connection, in the same step that no other thread can interrupt. It is also cleared before a certificate or key is loaded, so that the message is about that file.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-110.rkt` | 6 of 9 checks fail | all 9 pass |
| `tests/openssl/test-error-queue.rkt` in Racket's suite, new file | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-110.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 10 bytes there and back, us | 52.1 (51.2 to 58.2) | 54.6 (54.0 to 57.3) | +4.8% |
| 16,000 bytes there and back, us | 183 (180 to 235) | 191 (186 to 204) | +4.1% |
| look for input when there is none, us | 8.61 (8.38 to 10.2) | 8.95 (8.79 to 9.30) | +3.9% |

Each read or write makes one more foreign call, which costs 4% to 5% in these tests.

## Alternatives and tradeoffs

- **Clear the queue after each failure.** Cheaper, but every place that can fail has to do it, in Racket and in any other library in the process that uses OpenSSL. The OpenSSL manual asks for an empty queue before the operation.
- **Tradeoff:** the cost above.

## Not tested

macOS, Windows, and Racket BC.
