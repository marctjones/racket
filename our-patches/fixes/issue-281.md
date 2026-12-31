# 281: an impersonator contract in #:rest fails with an internal error

Issue #281. Branch `patch/281-arrow-impersonator-rest`. Files: `racket/collects/racket/contract/private/arrow-val-first.rkt`.

## Problem

`(->* () #:rest (listof (new-∀/c)) any)` and similar contracts failed at the first call with `procedure chaperone: non-chaperone result`. Racket has two kinds of wrappers: a chaperone may only refuse a value, an impersonator may replace it. `->` and `->*` choose by looking at the contracts on the arguments and results, and
forgot the rest arguments.

## Patch

The rest contract takes part in the choice. One line changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-281.rkt` | 4 of 7 checks fail | all 7 pass |
| `contract/arrow-star.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-281.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make ->* with #:rest, ns | 960 (934 to 1,016) | 1,000 (969 to 1,073) | +4.2% |
| make ->, ns | 478 (475 to 517) | 485 (470 to 509) | +1.3% |
| call with rest arguments, ns | 133 (131 to 151) | 139 (131 to 148) | +4.2% |

No measurable change: 4% in two rows, which is within the range of the runs.

## Alternatives and tradeoffs

- **Refuse such a contract when it is made.** Clear, but there is no reason to forbid it.
- **Tradeoff:** such a contract is now an impersonator contract, so it is refused where a chaperone contract is needed, for example as a key of `hash/c`. Before, it was accepted there and failed at the first call.

## Not tested

macOS, Windows, and Racket BC.
