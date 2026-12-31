# 23: tanh of a complex number with a large real part is nan

Issue #23. Branch `patch/23-tanh-large-complex`. Files: `racket/collects/racket/math.rkt`.

## Problem

`(tanh 400.0+1.0i)` gave `+nan.0+nan.0i`. The right answer is 1.0, up to the last digit. It happened when the real part was above about 355.

The code has a limit above which it gives the answer directly. The limit was meant to be a quarter of asinh of the largest flonum, but computing it overflowed, so the limit was infinity and never applied.

## Patch

The limit is now the number 177.0, which is a quarter of asinh of the largest flonum, rounded down. There the result differs from 1 by less than 1e-150.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-23.rkt` | 8 of 15 checks fail | all 15 pass |
| `racket/math.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-23.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| tanh, real, ns | 65.9 (65.1 to 66.6) | 65.4 (65 to 83.8) | -0.7% |
| tanh, complex, ns | 101 (100 to 104) | 101 (100 to 103) | +0.1% |
| tanh, complex with real part 170, ns | 100 (97.4 to 108) | 101 (99.8 to 103) | +0.6% |

No measurable change.

## Alternatives and tradeoffs

- **Compute the limit with a formula that doesn't overflow.** It gives 177.6 each time, so a number is simpler.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
