# 278: struct/dc contracts on different fields count as equivalent

Issue #278. Branch `patch/278-struct-dc-stronger-fields`. Files: `racket/collects/racket/contract/private/struct-dc.rkt`.

## Problem

```racket
(contract-equivalent? (struct/dc p [a integer?]) (struct/dc p [b integer?]))            ; #t
(contract-stronger? (struct/dc p [a integer?]) (struct/dc p [a integer?] [b string?]))  ; #t
```

The comparison paired the clauses of the two contracts by position. It didn't look at which field a clause is for, and it stopped at the end of the shorter list. A contract can be dropped because of such an answer.

## Patch

Each clause is compared with the clause of the other contract for the same field. If there is none, the answer is no. For equivalence, the number of clauses must be equal too.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-278.rkt` | 13 of 21 checks fail | all 21 pass |
| `contract/stronger.rkt` in Racket's suite, new cases | fail | pass |
| `contract/equivalent.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-278.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| stronger, 2 fields, us | 1.99 (1.89 to 2.10) | 2.10 (2.00 to 2.20) | +5.2% |
| stronger, 8 fields, ns | 828 (801 to 851) | 1,662 (1,556 to 1,757) | +100.9% |
| equivalent, 8 fields, ns | 832 (785 to 853) | 1,693 (1,617 to 1,754) | +103.5% |

Comparing two contracts with 8 fields takes 0.85 microseconds longer, twice the time, because the clause for the same field is looked up. With 2 fields the difference is 5%.

## Alternatives and tradeoffs

- **Sort the clauses when the contract is made.** Then the comparison could go through both lists once. But the order of the clauses decides the order of the checks, so a second list would be needed in every contract.
- **Tradeoff:** two contracts from the same place in the source that have an invariant can now be equivalent, which wasn't noticed before. That removes duplicates and doesn't lose a check.

## Not tested

macOS, Windows, and Racket BC.
