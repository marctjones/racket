# 275: a direct call skips the #:rest contract when optional arguments are left out

Issue #275. Branch `patch/275-direct-call-rest-contract`. Files: `racket/collects/racket/contract/private/arrow-val-first.rkt`.

## Problem

A caller could leave out the rest arguments of a function even when its contract refuses an empty list.

```racket
(provide (contract-out [h (->* () (integer?) #:rest (non-empty-listof integer?) any)]))
(h)            ; in another module: accepted, should be a contract violation
((values h))   ; refused, as it should be
```

For each exported function, `->*` makes a fast version for direct calls, with one clause for each number of arguments. Only the clause that takes all optional arguments applied the rest contract. The other clauses left the rest arguments out as if there were no contract on them.

## Patch

Every clause of a function with `#:rest` now applies the rest contract, to the empty list when no rest arguments are given. The slow version for keywords does the same.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-275.rkt` | 6 of 21 checks fail | all 21 pass |
| `contract/arrow-star.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-275.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| optional argument left out, with #:rest, ns | 13.0 (12.4 to 14.5) | 44.4 (42.3 to 45.4) | +240.0% |
| all arguments, with #:rest, ns | 69.7 (67.3 to 71.4) | 70.1 (68.2 to 72.4) | +0.7% |
| keyword contract, optional arguments left out, ns | 140 (138 to 141) | 150 (148 to 154) | +7.6% |
| no #:rest, ns | 11.6 (10.9 to 12.2) | 11.7 (10.9 to 12.7) | +1.1% |

A call that leaves out an optional argument of a function with `#:rest` costs about 30 ns more. That is the check that was skipped. With a keyword it is 7.6% (10 ns). Functions without `#:rest` do not change.

## Alternatives and tradeoffs

- **Work out once whether the rest contract accepts an empty list,** and skip the check if it does. That would save the 30 ns for `(listof integer?)`, which is the common case. It isn't right for a contract that depends on state, and it runs the contract when the module starts.
- **Tradeoff:** a program that left out arguments without noticing now gets a contract error.

## Not tested

macOS, Windows, and Racket BC.
