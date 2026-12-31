# 321: vectorof and vector/c: a flat contract can replace a wrapper

Issue #321. Branch `patch/321-vector-flat-comparison`. Files: `racket/collects/racket/contract/private/vector.rkt`.

## Problem

`(vectorof integer? #:flat? #t)` checks a vector once. `(vectorof integer?)` wraps a mutable vector, and also checks what is stored in it later. The comparison ignored the difference. In a tail call the wrapper could be dropped in favor of the flat check, and then the program could store a string in a vector of integers. The same for `vector/c`.

Also, the name of `(vectorof integer? #:eager 5)` did not show `#:eager`.

## Patch

A flat contract is not stronger than one that wraps, except for immutable vectors, where both check the same. They are equivalent only if both are flat, both wrap, or both are for immutable vectors.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-321.rkt` | 10 of 25 checks fail | all 25 pass |
| `contract/vector.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-321.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| stronger, vectorof, us | 3.16 (3.05 to 3.30) | 3.31 (3.17 to 3.73) | +4.8% |
| stronger, vectorof, flat, us | 3.27 (3.08 to 3.43) | 3.31 (3.25 to 3.68) | +1.0% |
| stronger, vector/c, us | 6.33 (6.02 to 6.92) | 6.55 (6.13 to 8.37) | +3.5% |
| equivalent, vectorof, us | 1.81 (1.77 to 2.26) | 1.91 (1.83 to 2.33) | +5.5% |
| apply vectorof, us | 1.70 (1.66 to 2.76) | 1.67 (1.61 to 2.21) | -1.8% |

The comparisons cost up to 6% more (0.1 to 0.2 microseconds), for the check whether a contract is flat. Applying a contract doesn't change.

## Alternatives and tradeoffs

- **Compare the kind of contract struct** and never say yes for two kinds. Shorter, but immutable vectors would lose the merge.
- **Tradeoff:** the name of a contract with `#:eager` changes, which shows in error messages.

## Not tested

macOS, Windows, and Racket BC.
