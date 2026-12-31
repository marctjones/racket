# 383: opt/c: predicate/c does not compile in a module

Issue #383. Branch `patch/383-opt-c-predicate`. Files: `racket/collects/racket/contract/private/opters.rkt`.

## Problem

`opt/c` could not be used on `predicate/c` or `(-> any/c boolean?)` inside a module.

```racket
#lang racket
(define c (opt/c (-> any/c boolean?)))
; opters.rkt: val: unbound identifier
```

The library gives `opt/c` two pieces of code for this contract: one that wraps a function, and one for a yes-or-no check without a wrapper. The second used a variable that doesn't exist.

## Patch

There is no second piece of code now (`#:flat #f`). A contract is flat when it can be checked once, at the start. This one checks the result of every call, so it isn't flat. Without `opt/c` it isn't flat either.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-383.rkt` | 8 of 8 checks fail | all 8 pass |
| `contract/opt-c.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine fixes of the fifth batch. Median of 7 runs and the range (`fixes/bench-issue-383.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make the contract, ns | 29.0 (24.8 to 35.5) | 32.9 (29.1 to 36.9) | +13.6% |
| get a predicate, opt/c, ns | 455 (444 to 478) | 452 (447 to 489) | -0.7% |
| call a predicate, predicate/c, ns | 148 (145 to 151) | 148 (145 to 153) | -0.1% |

The code that makes and applies such a contract is the same, and the differences are within the range of the runs. The case that did not compile has no time before.

## Alternatives and tradeoffs

- **Make `val` the right variable.** The module would compile, and `(opt/c (or/c predicate/c #f))` would then accept a function that returns 5, without an error. That is worse than an error at compile time.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
