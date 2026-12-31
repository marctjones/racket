# 120: a contract check can disappear from a function that is wrapped many times

Issue #120. Branch `patch/120-less-than-ctc-stronger`. Files: `racket/collects/racket/contract/private/misc.rkt`.

## Problem

Racket drops a contract on a function when it already has a stronger one. `(contract-stronger? (</c 1) string?)` said yes, since the function that compares `</c` and `>/c` had no answer for other contracts, and no answer counts as true. After 10 wrappers, when Racket starts merging them, a
contract such as `(-> any/c list?)` was dropped, and wrong values passed.

## Patch

The comparison answers `#f` for every other contract.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-120.rkt` | 5 of 28 checks fail | all 28 pass |
| `contract/stronger.rkt` in Racket's suite, 5 new cases | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the second batch. Median of 7 runs and the range (`fixes/bench-issue-120.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| </c against </c, ns | 349 (329 to 365) | 360 (336 to 387) | +3.2% |
| </c against between/c, ns | 425 (399 to 488) | 417 (399 to 436) | -1.8% |
| </c against string?, ns | 253 (231 to 257) | 387 (371 to 412) | +53.4% |
| call a function with 5 wrappers, us | 2.43 (2.33 to 2.65) | 2.50 (2.39 to 2.71) | +2.8% |

Comparing `</c` with an unrelated contract takes 0.13 microseconds longer, since a wrong yes is quicker than a no, which makes Racket try its other ways to compare. Comparing two number contracts and calling a wrapped function do not change measurably. A function whose checks were dropped by mistake is checked again, which takes time.

## Alternatives and tradeoffs

- **Refuse answers that aren't booleans** in `contract-stronger?`. It would find other mistakes like this one, also in contracts that people write themselves, but it could break them.
- **Tradeoff:** a program that passed wrong values without noticing now gets a contract error.

## Not tested

macOS, Windows, and Racket BC.
