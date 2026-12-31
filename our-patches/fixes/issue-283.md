# 283: six small faults in contract combinators

Issue #283. Branch `patch/283-small-contract-faults`. Files: `racket/collects/racket/contract/private/and.rkt`, `racket/collects/racket/contract/private/arity-checking.rkt`, `racket/collects/racket/contract/private/case-arrow.rkt`, `racket/collects/racket/contract/private/orc.rkt`, `racket/collects/racket/contract/private/parametric.rkt`, `racket/collects/racket/contract/private/prop.rkt`.

## Problem

- Comparing `first-or/c` with `or/c` raised an internal error.
- `make-contract`, `make-chaperone-contract` and `make-flat-contract` ignored `#:equivalent`.
- `(and/c natural? (>=/c +inf.0))` and `(and/c exact-integer? (<=/c -inf.0))` raised an error when they were made.
- `(parametric->/c [a] integer?)` raised an internal error, because the body must be a contract struct.
- `case->` blamed the function when the caller passed a keyword that isn't in the contract.
- A message about a mandatory keyword had the keyword and the function swapped.

## Patch

Each one is a change of a line or two where the fault is:

- `first-or/c` uses the general comparison.
- The argument is passed on.
- With an infinite bound that leaves no integers, `and/c` makes an ordinary combination of the two contracts.
- The body is turned into a contract as everywhere else.
- `case->` swaps the blame, as `->` does.
- The parts of the message are in the right order.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-283.rkt` | 17 of 54 checks fail | all 54 pass |
| `contract/arrow-star.rkt` in Racket's suite, new cases | fail | pass |
| `contract/case-arrow.rkt` in Racket's suite, new cases | fail | pass |
| `contract/make-contract.rkt` in Racket's suite, new cases | fail | pass |
| `contract/or-and.rkt` in Racket's suite, new cases | fail | pass |
| `contract/parametric.rkt` in Racket's suite, new cases | fail | pass |
| `contract/stronger.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the third batch (275 to 283). Median of 7 runs and the range (`fixes/bench-issue-283.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| and/c natural? with a bound, ns | 423 (384 to 437) | 443 (395 to 497) | +4.7% |
| compare first-or/c, ns | 795 (781 to 813) | 780 (757 to 792) | -1.9% |
| call through parametric->/c, us | 4.32 (4.16 to 4.47) | 4.32 (4.16 to 4.44) | +0.1% |
| call through case->, ns | 281 (277 to 326) | 283 (268 to 509) | +0.5% |

No measurable change.

## Alternatives and tradeoffs

- **One branch for each fault.** They are independent and small, so they share one branch here. To send one upstream, take it out of the commit.
- **Tradeoff:** none found. Two `first-or/c` contracts with the same parts in another order still count as equivalent, although the order can matter for `first-or/c`. That was so before, and is not changed here.

## Not tested

macOS, Windows, and Racket BC.
