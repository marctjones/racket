# 26: string->number and read raise the wrong exception for some exact polar numbers

Issue #26. Branch `patch/26-exact-polar-infinite`. Files: `racket/src/cs/schemified/expander.scm`, `racket/src/expander/read/number.rkt`.

## Problem

`#e33e400@1` is an exact number in polar form that is too large to work out. `string->number` should return `#f` for it, and `read` should raise `exn:fail:read`. Both raised an error from `inexact->exact` instead. A program that reads untrusted data and handles `exn:fail:read` didn't catch it.

## Patch

Before the conversion, the code checks that both parts are finite. When one isn't, it reports "no exact representation", as the reader does for other numbers that have none.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-26.rkt` | 7 of 12 checks fail | all 12 pass |
| `racket/number.rktl` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 13 fixes of the sixth batch. Median of 7 runs and the range (`fixes/bench-issue-26.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| string->number "12345", ns | 182 (181 to 186) | 198 (196 to 203) | +9.1% |
| string->number "3.14159", ns | 247 (245 to 251) | 253 (248 to 259) | +2.6% |
| string->number "1.5@2.5", ns | 650 (640 to 667) | 661 (652 to 801) | +1.7% |
| string->number "#e1.5@2.5", ns | 1,197 (1,189 to 1,223) | 1,224 (1,203 to 1,283) | +2.2% |
| string->number "#e1.5", ns | 293 (289 to 298) | 299 (293 to 312) | +1.9% |

The time for a polar number changes by no more than the runs differ. The first line, 16 ns for an integer, is outside the range of the runs, although the patch doesn't change what runs for an integer. I take it for an effect of where the code ends up in memory, but I did not prove that.

## Alternatives and tradeoffs

- **Work out the exact answer.** The size is finite, but sine and cosine are inexact, so the result would be exact digits of an inexact number, with hundreds of them.
- **Take the change made by Racket's developers.** They fixed this fault after 9.4. Their change could replace this patch, and this patch goes away when we move to a newer Racket.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
