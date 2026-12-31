# 103: memcpy and memmove mix up the source offset

Issue #103. Branch `patch/103-memcpy-offsets`. Files: `racket/src/cs/rumble/foreign.ss`.

## Problem

Two documented forms copied the wrong data.

```racket
(memcpy d src 2 5)          ; from offset 2, 5 bytes: copied 2 bytes
(memcpy b 0 a 3 2 _scheme)  ; from element 3 of a: copied from element 0
```

The first form used the source offset as the count. The second concerns memory that holds Racket values (`'nonatomic`): the source offset was computed from the destination. When the two differ, the copy can go past the end of a block.
An overlapping `memmove` in such memory also copied values that it had just written.

## Patch

The count and the source offset are taken from the right arguments. A `memmove` within one block goes from the end when the source comes first.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-103.rkt` | 6 of 19 checks fail | all 19 pass |
| `foreign-test.rktl` in Racket's suite, all offsets and counts in blocks of 8 | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-103.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| memcpy, 16 bytes, ns | 24.8 (23.8 to 24.9) | 26.2 (25.1 to 27.9) | +5.8% |
| memcpy, 64 KB, us | 1.61 (1.58 to 1.94) | 1.63 (1.61 to 1.93) | +1.1% |
| memcpy with offsets, 16 bytes, ns | 27.4 (26.3 to 28.8) | 28.7 (27.7 to 29.7) | +4.6% |
| memmove, 64 KB, overlapping, us | 1.15 (1.12 to 1.18) | 1.15 (1.13 to 1.16) | -0.1% |
| memcpy, 1,000 Racket values, us | 4.01 (3.87 to 4.79) | 4.16 (4.08 to 4.70) | +3.6% |
| memmove, 900 Racket values, overlapping, us | 3.65 (3.56 to 3.82) | 3.56 (3.51 to 3.63) | -2.3% |

Copies of 16 bytes come out 5% slower (1.4 ns), although the patch does not change that path beyond one argument. I take it as noise or code placement. The rest shows no measurable difference.

## Alternatives and tradeoffs

- **Always copy through a temporary block.** Simple and right for every overlap, but slower and it allocates.
- **Tradeoff:** none found. A program that passed the count twice to work around the first fault keeps working only if the offset was meant.

## Not tested

macOS, Windows, and Racket BC.
