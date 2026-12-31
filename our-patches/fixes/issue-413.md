# 413: `set=?` and `subset?` on lists take quadratic time

Issue #413. Branch `patch/413-list-set-compare`. File: `racket/collects/racket/private/set.rkt`. It continues `patch/68-long-list-sets` and needs it.

## Problem

`set=?`, `subset?` and `proper-subset?` on lists called `member` on one list for every element of the other.

## Patch

If the first list has more than 16 elements, the other one goes into a hash table first, as in the patch for issue 68. Both ways compare with `equal?`, so the answers are the same.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/list-set-compare.rkt`: two lists of 4,000 take at most 5 times as long as making hash-based sets of them; 15,000 random comparisons give the same answer as hash-based sets | fails: 124 to 248 ms against 0.7 ms | passes |
| New cases in `set.rktl` in Racket's suite, with lists of 20,000 | one fails: 23 seconds | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first three batches. Median of 5 runs and the range (`fixes/bench-list-set-compare.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| set=?, lists of 5, ns | 424 (417 to 435) | 464 (460 to 539) | +9.5% |
| subset?, lists of 5, ns | 221 (216 to 231) | 232 (230 to 327) | +5.2% |
| set=?, lists of 16, ns | 4382 (4336 to 5636) | 4343 (4250 to 4720) | -0.9% |
| subset?, lists of 16, ns | 2190 (2125 to 2532) | 2145 (2093 to 2163) | -2.0% |
| set=?, lists of 20, ns | 6696 (6668 to 6744) | 4159 (4059 to 4237) | -37.9% |
| subset?, lists of 20, ns | 3296 (3268 to 3365) | 2073 (1989 to 2105) | -37.1% |
| set=?, lists of 1000, ms | 15.9 (15.7 to 16.1) | 0.22 (0.22 to 0.22) | -98.6% |
| subset?, lists of 1000, ms | 8.00 (7.78 to 8.10) | 0.14 (0.12 to 0.18) | -98.3% |
| proper-subset?, lists of 999 and 1000, ms | 15.8 (15.7 to 16.4) | 0.22 (0.20 to 0.22) | -98.6% |
| set=?, lists of 8000, ms | 1005 (998 to 1021) | 1.47 (1.36 to 1.61) | -99.9% |
| subset?, lists of 8000, ms | 503 (499 to 511) | 0.71 (0.64 to 0.84) | -99.9% |
| proper-subset?, lists of 7999 and 8000, ms | 1005 (996 to 1027) | 1.33 (1.25 to 1.39) | -99.9% |
| subset?, first element is missing, ns | 125603 (125314 to 129643) | 366890 (355655 to 379494) | +192.1% |



## Alternatives and tradeoffs

- **Tradeoff:** the table is filled before the first comparison. When the first element is already missing, `subset?` on 8,000 elements takes 0.37 ms instead of 0.13 ms.
- **Tradeoff:** an element with a slow or wrong `equal-hash-code` now has that code called. The same is true for hash-based sets.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
