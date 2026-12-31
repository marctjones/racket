# 119: peek-bytes! with a start position overwrites the wrong bytes

Issue #119. Branch `patch/119-peek-bytes-start`. File: `racket/src/io/port/bytes-input.rkt`.

## Problem

`(peek-bytes! buffer 0 in 2 5)` should fill positions 2 to 5. When the port gives its bytes in pieces, as a network connection or a
custom port can, everything after the first piece goes to the wrong place. The call reports success, so this is silent damage to data.

```racket
; `in` gives "abcdef" one byte at a time, and `b` is #"......"
(peek-bytes! b 0 in 2 5)
b ; #".bc...", should be #"..abc."
```

After the first piece the loop went on at `got` and up to `amt`, which are counts, and not positions in the buffer. The two are the
same only when the start is 0, and so `peek-bytes` was never affected.

## Patch

The loop goes on at `(+ start got)` and up to `end`, as `read-bytes!` does.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/port-pieces.rkt` (21 checks) | 6 fail | all pass |
| `port.rktl` in Racket's suite, with 3 new cases | 2 fail | all pass |

The checks also cover `read-bytes!`, `read-string!` and `peek-string!`, which were right already.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. This build also has the fix for 92. Nanoseconds per call, median of 9
runs and the range (`fixes/bench-ports.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| peek-bytes!, 16 bytes at once | 35.0 (31.4 to 47.8) | 33.7 (31.5 to 56.1) | -3.8% |
| peek-bytes!, 16 bytes in 4 pieces | 343 (284 to 409) | 347 (319 to 580) | +1.4% |
| read-bytes!, 16 bytes in 4 pieces, not changed | 363 (285 to 504) | 365 (303 to 587) | +0.4% |

No measurable cost: it is one addition for each piece.

## Alternatives and tradeoffs

- **One loop for reading and peeking.** `do-read-bytes!` and `do-peek-bytes!` are nearly the same, and that is how one of them could be
  wrong. Joining them would prevent the next such fault, but changes more of Racket's source than the one line here.
- **Tradeoff:** none known. No program can have relied on the old result, since it depended on how the bytes arrived.

## Not tested

macOS, Windows, Racket BC, and a real network connection; the test uses a custom port that gives 1 or 2 bytes at a time.
