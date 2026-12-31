# 320: class/c: a contract that checks less counts as stronger

Issue #320. Branch `patch/320-class-c-comparison`. Files: `racket/collects/racket/private/class-c.rkt`.

## Problem

```racket
(contract-stronger? (class/c) (class/c [m (->m integer? integer?)]))    ; #t, should be #f
(contract-equivalent? (class/c) (class/c [m (->m integer? integer?)]))  ; #t, should be #f
```

The comparison went through the members of the first contract and looked for them in the second. The rule is the other way around: everything that the second one asks for must be in the first. Racket can drop a contract because of such an answer, and then a check is lost.

Three kinds of members were also compared in the wrong direction. The user of a class supplies the init arguments, and a subclass supplies the methods for `inner` and `override`. A contract is stronger there if it asks for less.

## Patch

The loops go through the members of the second contract. For init arguments, `inner` and `override` the two sides are swapped. Equivalence now needs the same members on both sides.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-320.rkt` | 27 of 55 checks fail | all 55 pass |
| `contract/class.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-320.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| stronger, the same members, us | 8.09 (7.77 to 8.30) | 8.10 (7.70 to 9.56) | +0.2% |
| stronger, more members, us | 2.61 (2.48 to 2.94) | 2.45 (2.38 to 2.87) | -5.9% |
| equivalent, the same members, us | 8.01 (7.67 to 8.45) | 15.7 (15.2 to 17.5) | +95.8% |
| make a contract, us | 2.38 (2.12 to 2.47) | 2.34 (2.17 to 2.66) | -1.7% |

`contract-equivalent?` takes twice the time, 8 microseconds more for a class with 4 members, since it now goes through the members of both sides. The rest doesn't change measurably.

## Alternatives and tradeoffs

- **Answer yes only for the same contract object.** Much simpler, and no check could be lost. Two contracts from two modules would then never be merged, so wrappers could pile up.
- **Tradeoff:** two contracts that were merged by mistake are now both applied, which takes time.

## Not tested

macOS, Windows, and Racket BC.
