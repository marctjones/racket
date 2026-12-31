# 384: opt/c: an or/c with an impersonator branch claims to be a chaperone contract

Issue #384. Branch `patch/384-opt-c-or-chaperone`. Files: `racket/collects/racket/contract/private/opters.rkt`.

## Problem

A chaperone contract may only refuse a value or hand it on. An impersonator contract may change it. Racket uses the difference: some places only accept chaperone contracts.

In `(opt/c (or/c integer? (-> integer? integer?) c))`, `opt/c` looked only at the first branch that needs a wrapper, here the function. When `c` is an impersonator contract, the result still said that it is a chaperone contract. `struct/c` then accepted it for an immutable field, and reading the field failed with an internal error. With the branches in the other order the answer was right.

## Patch

With two or more such branches, `opt/c` already makes the ordinary `or/c` as well and calls it. The patch asks that contract whether it is a chaperone contract, and combines the answer with those of the other branches.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-384.rkt` | 4 of 6 checks fail | all 6 pass |
| `contract/opt-c.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-384.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make, two higher-order branches, us | 2.44 (2.28 to 2.48) | 2.51 (2.40 to 2.65) | +3.1% |
| apply to a function, us | 4.78 (4.58 to 4.96) | 4.77 (4.67 to 4.97) | -0.3% |
| make, one higher-order branch, ns | 90.2 (84.3 to 101) | 86.1 (83.8 to 94.3) | -4.5% |

No measurable change. An `or/c` with several higher-order branches takes 2.5 us to make, because `opt/c` makes the ordinary contract inside. That was so before.

## Alternatives and tradeoffs

- **Combine what `opt/c` knows about each branch.** Not possible: for a branch that `opt/c` doesn't know, the answer is a piece of code that uses a variable, and the definition of that variable is thrown away in this case.
- **Tradeoff:** a program that passed such a contract where a chaperone contract is needed now gets an error where it makes the contract, and not later where it uses the value.

## Not tested

macOS, Windows, and Racket BC.
