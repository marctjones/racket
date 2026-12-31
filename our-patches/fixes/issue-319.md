# 319: instanceof/c: comparing contracts raises an arity error

Issue #319. Branch `patch/319-instanceof-c-comparison`. Files: `racket/collects/racket/private/class-c.rkt`.

## Problem

`(contract-stronger? (instanceof/c (subclass?/c c%)) integer?)` raised an arity error. The comparison means to ask `flat-instanceof/c?`, whether the other contract is of the same kind. The question mark was missing, so it called the constructor of the struct, with the wrong number of arguments. Racket also compares contracts in a tail call from one contracted function to another, so a correct program could fail there.

## Patch

The question mark is added.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-319.rkt` | 3 of 5 checks fail | all 5 pass |
| `contract/instanceof.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-319.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make a contract, ns | 225 (214 to 250) | 235 (203 to 269) | +4.4% |
| apply it, ns | 472 (446 to 509) | 478 (453 to 487) | +1.3% |

Making and applying the contract don't change measurably. The comparison itself can't be timed, because it raised an error before.

## Alternatives and tradeoffs

- **Always answer no.** Shorter and safe, but then a loop of tail calls would add a wrapper at each step.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
