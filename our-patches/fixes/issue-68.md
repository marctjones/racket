# 68: `remove*` and set operations on two long lists take quadratic time

Issue #68. Branch `patch/68-long-list-sets`. Files: `racket/collects/racket/private/list.rkt`, `set.rkt`.

## Problem

`remove*` compared every element of one list with every element of the other. So did `set-union`, `set-intersect` and `set-subtract` on lists.

## Patch

If both lists have more than 16 elements and the comparison is `equal?`, `eqv?`, `eq?` or `equal-always?`, the values go into a hash table first. Other comparisons and
short lists go the old way.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/remove-star-long.rkt`: lists of 20,000, and random lists compared with a simple definition | fails: 3 to 6.3 s for each operation, limit 1 s | passes |
| `list.rktl` and `set.rktl` in Racket's suite, with 7 and 5 new cases | 1 fails in each (3.8 s and 22.8 s) | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-remove-star-long.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| remove*, two lists of 10, ms | 0.00 (0.00 to 0.00) | 0.00 (0.00 to 0.00) | +4.2% |
| remove*, two lists of 100, ms | 0.08 (0.08 to 0.08) | 0.01 (0.01 to 0.01) | -88.3% |
| remove*, two lists of 4000, ms | 122 (122 to 126) | 0.32 (0.32 to 0.34) | -99.7% |
| remove*, 1 value from 4,000, ms | 0.08 (0.08 to 0.09) | 0.08 (0.08 to 0.08) | -4.3% |
| remove*, two lists of 1,000 strings, ms | 24.4 (24.3 to 24.6) | 0.31 (0.30 to 0.32) | -98.7% |
| set-subtract, two lists of 4,000, ms | 124 (124 to 132) | 0.36 (0.34 to 0.38) | -99.7% |

Lists of 100 are already 8 times faster. For two lists of 10 there is no measurable difference.

## Alternatives and tradeoffs

- **Leave it, and tell people to use a hash table.** The documentation doesn't warn, and the slowness shows only with large input.
- **Tradeoff:** a comparison through `equal?` on a struct now calls the struct's hash procedure as well. If that disagrees with its `equal?`, which is a bug in the program, the result changes. A long list needs
  memory for the table while the operation runs.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
