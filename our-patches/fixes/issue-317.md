# 317: object/c: a member without a contract breaks the second contract on an object

Issue #317. Branch `patch/317-object-c-bare-member`. Files: `racket/collects/racket/private/object-c.rkt`.

## Problem

An `object/c` can name a member without a contract, which only says that the member must exist. Putting two such contracts on one object raised an internal error.

```racket
(define (mk) (object/c m [n (->m integer? integer?)]))
(contract (mk) (contract (mk) o 'p1 'n1) 'p2 'n2)
; contract-equivalent?: contract violation, given: #<just-check-existence>
```

This happens when an object passes through two modules that both write such a contract. Racket compares the two, to drop one if they are the same. A member without a contract is stored as a marker, and the comparison took the marker for a contract.

## Patch

In the comparison, the marker counts as `any/c`. A contract that only asks for a member to exist is weaker than any contract on that member, and a contract that doesn't name the member at all is not stronger than one that does.

A message that lists one field called it a method, and now says field. A list of checks that nothing used is removed.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-317.rkt` | 10 of 10 checks fail, 2 more depend on the first | all 12 pass |
| `contract/object.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-317.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| stronger, 2 methods, us | 4.55 (4.27 to 5.52) | 4.54 (4.29 to 4.99) | -0.0% |
| equivalent, 2 methods, us | 4.61 (4.41 to 5.24) | 4.61 (4.48 to 4.96) | -0.1% |
| put a contract on an object, us | 12.8 (12.3 to 14.4) | 13.2 (12.7 to 14.1) | +2.7% |
| put a second contract on an object, us | 25.0 (22.9 to 35.5) | 24.4 (23.3 to 28.4) | -2.5% |

The comparison costs 3% to 5% more, which is within the range of the runs. Putting a contract on an object doesn't change measurably.

## Alternatives and tradeoffs

- **Store `any/c` in place of the marker.** One change for the whole file, but the marker is also used to leave such methods out when the wrappers are made, which makes calls faster, and to print the contract.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
