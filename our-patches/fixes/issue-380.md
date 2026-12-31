# 380: object/c: methods after a bare one get no contract or a wrong one

Issue #380. Branch `patch/380-object-c-bare-method-order`. Files: `racket/collects/racket/private/object-c.rkt`.

## Problem

```racket
(define c (object/c m [n (->m integer? any)] [z (->m symbol? any)]))
```

Here `m` must exist, `n` takes an integer and `z` takes a symbol. In fact `n` was not checked at all, and `z` was checked with the contract of `n`. `instanceof/c` with `class/c` had the same fault. There was no error, so a module that relied on such a contract was open to wrong values.

The macro makes one variable for each method that has a contract. To match them up with the names, it went through the variables and the names of all methods side by side. After `m`, which has a name and no variable, the two lists were out of step.

## Patch

Methods without a contract are taken out of the list of names first.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-380.rkt` | 8 of 11 checks fail | all 11 pass |
| `contract/object.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-380.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| apply object/c, us | 13.1 (12.5 to 14.7) | 12.9 (12.5 to 14.7) | -1.3% |
| call the first method, ns | 118 (114 to 203) | 119 (109 to 132) | +0.1% |
| call the last method, ns | 123 (113 to 150) | 120 (109 to 125) | -2.7% |
| call a method, instanceof/c, ns | 115 (106 to 131) | 128 (112 to 142) | +11.0% |
| call a method after a bare one, ns | 111 (102 to 127) | 111 (106 to 200) | +0.0% |

No measurable change. One row shows 11%, but the ranges overlap, and the code for that contract is the same.

## Alternatives and tradeoffs

- **Make a variable for each method,** also for those without a contract, and pass `#f`. Then nothing can get out of step, but calls of such methods would go through one more test.
- **Tradeoff:** a program that passed wrong values without noticing now gets a contract error. Two methods that got each other's contract now get their own.

## Not tested

macOS, Windows, and Racket BC.
