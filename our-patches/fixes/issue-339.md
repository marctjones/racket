# 339: match: (mlist p ...) never ends for a cyclic list

Issue #339. Branch `patch/339-match-mlist-cyclic`. Files: `racket/collects/racket/match/parse-helper.rkt`.

## Problem

A mutable list can contain itself. `(match lst [(mlist a ...) a])` on such a list never ended and used up the memory. `list` patterns check first that the value is a list. For `mlist` that check was left out where the pattern repeats.

## Patch

A repeated `mlist` pattern first checks with `mlist?` that the value is a list, which is false for a cyclic one.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-339.rkt` | 3 of 8 checks fail | all 8 pass |
| `match/examples.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-339.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 3 elements, ns | 37.6 (33.8 to 38.5) | 41.1 (37.6 to 82.7) | +9.5% |
| 100 elements, ns | 976 (926 to 1,050) | 1,136 (1,075 to 1,628) | +16.4% |
| 100 elements, a pattern inside, ns | 977 (953 to 1,200) | 1,135 (1,092 to 1,320) | +16.1% |
| a list, 100 elements, ns | 979 (921 to 1,140) | 955 (936 to 1,303) | -2.5% |

A list of 100 elements takes 16% longer (0.16 microseconds), and one of 3 elements 3 ns, since the list is walked once more to see that it ends. `list` patterns do this too, and take about as long.

## Alternatives and tradeoffs

- **Stop in the loop** when it comes back to a pair that it has seen. One pass in place of two, but slower for each element and more code.
- **Tradeoff:** the list is walked once more.

## Not tested

macOS, Windows, and Racket BC.
