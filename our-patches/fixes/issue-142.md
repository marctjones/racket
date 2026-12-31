# 142: hashing, reading or writing a large byte string stops every other thread

Issue #142. Branch `patch/142-long-operations`. Files: `racket/src/io/sha/main.rkt`, `io/host/thread.rkt`, `io/port/transfer.rkt` (new), `fd-port.rkt`, `bytes-input.rkt`, `bytes-output.rkt`.

## Problem

Racket switches between threads by counting steps of Racket code. A call into C counts as one step, however long it takes. SHA digests, and single reads and writes of a file, handed the whole byte string to C at once.
A window or a server stood still for that time: 1.1 s for the SHA-256 of 400 MB.

## Patch

Digests go in pieces of 1 MB, and reads and writes in pieces of up to 4 MB. After each piece, other threads get a turn. In atomic mode no turn is given.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/large-hash-others-run.rkt`: the longest wait of another thread, and digests around the size of a piece | fails: others wait for the whole time | passes |
| `thread.rktl` in Racket's suite, with 21 new cases | 3 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-large-hash-others-run.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| others wait, sha256-bytes, 100 MB, ms | 280 (275 to 303) | 3.44 (3.15 to 3.66) | -98.8% |
| others wait, sha1-bytes, 100 MB, ms | 129 (129 to 132) | 1.59 (1.58 to 2.53) | -98.8% |
| others wait, write-bytes, 100 MB, ms | 22.5 (21.1 to 28.1) | 1.20 (1.08 to 1.25) | -94.7% |
| others wait, read-bytes!, 100 MB, ms | 15.9 (15.8 to 20.2) | 0.85 (0.76 to 0.99) | -94.7% |
| sha256-bytes, 100 MB, ms | 303 (276 to 383) | 284 (277 to 300) | -6.3% |
| write-bytes, 100 MB, ms | 77.1 (75.8 to 79.8) | 75.4 (73.8 to 79.5) | -2.2% |
| read-bytes!, 100 MB, ms | 16.7 (16.5 to 17.7) | 16.8 (16.5 to 18.5) | +0.4% |
| sha1-bytes, 100 bytes, ns | 345 (343 to 509) | 347 (346 to 352) | +0.7% |

Waits are under 4 ms, and the operations take as long as before.

## Alternatives and tradeoffs

- **Run the digest in another system thread.** It would use a second core, and needs a copy of the bytes, because the garbage collector can move them.
- **Tradeoff:** another thread can now change the byte string while it is being hashed or written. That was possible before for a write that the system did in parts.
- `read-bytes` of 400 MB still holds up others for about 0.3 s: that is the time to allocate the result, and this patch doesn't change allocation.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
