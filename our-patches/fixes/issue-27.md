# 27: the HTTP client accepts a response that is cut off

Issue #27. Branch `patch/27-http-early-end`. Files: `racket/collects/net/http-client.rkt`.

## Problem

If a connection ended in the middle of a chunked response, the client returned what it had as if it were complete. If the cut was inside a chunk, the rest was filled with bytes of the chunk before.

```racket
;; the server sends "5\r\nSECRE\r\n5\r\nab" and closes
(port->bytes in) ; #"SECREabCRE"
```

A body shorter than its `Content-Length` was accepted too. Besides that, a server could declare a huge chunk and make the client allocate that much, a negative size was accepted, and chunk extensions, which the HTTP specification allows, were an error.

## Patch

Chunks are copied through one buffer of 4,096 bytes. An early end raises `exn:fail:network` with "Connection ended early", which the library already used for a header that is cut off. A size must be hexadecimal digits, and an extension after `;` is ignored.
A body with a `Content-Length` must have that many bytes. A response with neither ends where the connection ends, as before.

A `304 Not Modified`, a `204 No Content` and a 1xx response have no body, but they may state a length. For these, an early end is not an error. The first version of this patch got that wrong, and the independent check found it.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-27.rkt` | 6 of 12 checks fail | all 12 pass |
| `http-client.rkt` in Racket's suite (`net-test`), 11 new cases | 6 fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-27.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 10 chunks of 100 bytes, us | 336 (327 to 351) | 331 (311 to 345) | -1.7% |
| 5,000 chunks of 100 bytes, ms | 7.58 (7.19 to 7.72) | 7.05 (6.85 to 7.30) | -7.0% |
| 4 chunks of 1 MB, ms | 17.6 (16.9 to 18.8) | 18.7 (18.0 to 19.0) | +6.0% |
| 4 MB with a Content-Length, ms | 19.4 (19.0 to 19.9) | 19.5 (18.7 to 23.0) | +0.0% |

Many small chunks are 7% faster, since no byte string is allocated for each. Chunks of 1 MB come out 6% slower, as they are copied in pieces of 4 KB, with ranges that overlap. The rest shows no difference.

## Alternatives and tradeoffs

- **Only log the early end.** Nothing breaks, but callers still can't tell.
- **Be strict for chunks, not for `Content-Length`.** Some servers send a wrong length. Browsers and curl treat a short body as an error, so I went with strict. To leave it out, take the change to `copy-bytes` out of the patch.
- **A larger buffer** would win back the 6% for large chunks and cost memory for each response.
- **Tradeoff:** programs that worked with servers that close early now get an exception while they read the body.

- On a connection that stays open, a 304 with a length still waits for bytes that never come. That was so before the patch.

## Not tested

macOS, Windows, and Racket BC. HTTPS and compressed responses go through the same code, but were not tested with a cut.
