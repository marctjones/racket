# 276: contracts on functions with different #:rest contracts count as equivalent

Issue #276. Branch `patch/276-arrow-stronger-rest`. Files: `racket/collects/racket/contract/private/arrow-val-first.rkt`.

## Problem

`(contract-stronger? (->* () #:rest (listof integer?) any) (->* () #:rest (listof string?) any))` said yes, and `contract-equivalent?` did too. The comparison looked at the arguments, keywords and results, but not at the rest contract. Racket uses these answers to drop a contract that seems redundant,
so a needed check could disappear, as in issue 120.

Comparing functions with a different number of results raised an internal error from `andmap`.

## Patch

The rest contracts are compared, in the same direction as other arguments. If only one side has a rest contract, the answer is no. The number of results is compared first.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-276.rkt` | 13 of 22 checks fail | all 22 pass |
| `contract/stronger.rkt` in Racket's suite, new cases | fail | pass |
| `contract/equivalent.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-276.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| stronger, with #:rest, us | 3.29 (3.23 to 3.47) | 5.26 (4.99 to 5.40) | +59.5% |
| stronger, without, us | 4.80 (4.72 to 4.98) | 4.94 (4.70 to 4.98) | +2.9% |
| equivalent, without, us | 4.85 (4.61 to 5.16) | 4.96 (4.70 to 5.47) | +2.1% |
| tail call with a function as its result, us | 6.41 (6.31 to 6.75) | 6.42 (6.37 to 8.03) | +0.2% |

Comparing two functions with `#:rest` takes 2 microseconds longer, since the rest contracts are now compared. Without `#:rest` nothing changes measurably.

## Alternatives and tradeoffs

- **Say yes in more cases** when only one side has `#:rest`. A function that accepts any rest arguments also accepts none, so some of these answers could be yes. A wrong no only costs time, and a wrong yes loses a check, so the patch keeps it simple.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
