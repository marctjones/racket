# 435: Shifting 0 left by a large number runs out of memory

Issue #435. Branch `patch/435-shift-zero`. Files: `racket/src/ChezScheme/s/5_3.ss`.

## Problem

`(arithmetic-shift 0 (expt 2 40))` is 0. Racket tried to make room for a number of 2^40 bits first and ended the whole process with "out of memory". A shift by a number that isn't a fixnum went around a loop that takes one fixnum off each time, so it practically never ended.

The code is in Chez Scheme.

## Patch

- A left shift of 0 gives 0 at once.
- A left shift of any other number by more than a fixnum is an "out of memory" error, which a program can catch.
- A right shift by more than a fixnum gives 0 or -1 at once.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-435.rkt` | ends the process with "out of memory" at the third check | all 11 pass |
| `racket/number.rktl` in Racket's suite, new cases | end the process | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-435.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 100,000 small left shifts, us | 224 (219 to 231) | 224 (221 to 233) | +0.0% |
| 100,000 small right shifts, us | 199 (193 to 205) | 209 (202 to 212) | +5.2% |
| 100,000 shifts of 1 by 100, ms | 2.57 (2.45 to 2.81) | 2.49 (2.41 to 2.61) | -3.0% |
| 100,000 shifts of 0 by 100, ms | 1.67 (1.65 to 1.79) | 0.675 (0.657 to 0.681) | -59.5% |
| 100,000 right shifts of a 281-bit number, ms | 3.08 (3 to 3.52) | 3.06 (2.95 to 3.2) | -0.9% |

Shifting 0 is 2.5 times as fast. The others don't change beyond the range of the runs, except that small right shifts are 5% slower at the median with ranges that overlap.

## Alternatives and tradeoffs

- **Take the change made by Racket's developers.** They fixed the same two points after 9.4, so this patch is not needed there, and it goes away when we move to a newer Racket. We keep ours for now, because it is tested here.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC. Chez Scheme's own test suite wasn't run either.
