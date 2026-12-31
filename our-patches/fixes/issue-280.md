# 280: dynamic->*: leaving out an optional argument is an internal error

Issue #280. Branch `patch/280-dynamic-arrow-optional`. Files: `racket/collects/racket/contract/private/arrow-val-first.rkt`.

## Problem

A function with a contract from `dynamic->*` raised an internal error when the caller left out an optional argument, which is what optional means. As in issue 275, the contract on the rest arguments wasn't checked when there were none.

## Patch

The loop over the optional contracts stops when the arguments end, and the rest contract then gets the empty list.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-280.rkt` | 3 of 5 checks fail, then it stops with an error | all 10 pass |
| `contract/arrow.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-280.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| all arguments, ns | 425 (421 to 432) | 431 (426 to 434) | +1.3% |
| with rest arguments, ns | 517 (514 to 529) | 515 (507 to 523) | -0.3% |
| apply the contract, us | 3.44 (3.33 to 3.74) | 3.42 (3.35 to 3.63) | -0.7% |

No measurable change.

## Alternatives and tradeoffs

- **Make one clause for each number of arguments,** as `->*` does. Faster calls, but `dynamic->*` learns the number only at run time.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
