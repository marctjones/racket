# 71: `for/treelist` and `treelist-map` are slow

Issue #71. Branch `patch/71-treelist-build`. File: `racket/collects/racket/treelist.rkt`.

## Problem

Both added one element at a time to a treelist that can't be changed, so each step copied a part of the tree.

## Patch

They collect the elements in a list, and make the treelist from that at once.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/treelist-build.rkt`: time against the way through a list, and equal results for 14 sizes | fails: 4.2 and 4.3 times as long | passes |
| `treelist.rktl` in Racket's suite, with 34 new cases | all pass: they check results, since the gain in time is too small for a safe limit | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-treelist-build.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| for/treelist, 10 elements, ns | 99.1 (95.8 to 99.5) | 43.5 (42.5 to 47.5) | -56.1% |
| for/treelist, 10,000 elements, ms | 0.47 (0.47 to 0.48) | 0.05 (0.05 to 0.06) | -88.6% |
| for/treelist, 1,000,000 elements, ms | 76.0 (75.2 to 76.6) | 27.9 (26.7 to 30.4) | -63.3% |
| treelist-map, 10 elements, ns | 119 (119 to 120) | 81.5 (80.5 to 86.5) | -31.7% |
| treelist-map, 10,000 elements, ms | 0.49 (0.49 to 0.49) | 0.07 (0.07 to 0.08) | -85.1% |
| treelist-filter, 10,000 elements, ms | 0.26 (0.25 to 0.26) | 0.06 (0.06 to 0.07) | -75.5% |



## Alternatives and tradeoffs

- **Fill the tree's nodes directly.** Faster still. But a continuation captured in the loop could then change a treelist that is already finished. The test covers that.
- **Tradeoff:** the list needs memory while the loop runs, 16 bytes for each element.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
