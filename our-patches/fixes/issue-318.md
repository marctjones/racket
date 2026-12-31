# 318: dynamic-object/c: a repeated method name shifts the contracts

Issue #318. Branch `patch/318-dynamic-object-c-repeated`. Files: `racket/collects/racket/private/object-c.rkt`.

## Problem

`(dynamic-object/c '(m m n) (list c1 c2 c3) '() '())` combines `c1` and `c2` for `m`. But then `n` got no contract, or the one of another method: the function that finds the contract for a method went through the original names, with the repeats, side by side with the combined contracts.

## Patch

It goes through the combined names. One word changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-318.rkt` | 3 of 16 checks fail | all 16 pass |
| `contract/object.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-318.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| make a contract, us | 1.42 (1.36 to 1.63) | 1.43 (1.37 to 2.40) | +0.4% |
| apply it, us | 12.8 (12.3 to 13.3) | 12.5 (12.2 to 13.0) | -2.0% |
| call a method, ns | 171 (164 to 185) | 170 (160 to 175) | -0.7% |

No measurable change.

## Alternatives and tradeoffs

- **Refuse repeated names.** Simpler, but `object/c` allows them too, and the code to combine them is there on purpose.
- **Tradeoff:** a program that passed wrong values without noticing now gets a contract error.

## Not tested

macOS, Windows, and Racket BC.
