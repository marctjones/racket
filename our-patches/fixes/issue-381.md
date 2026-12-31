# 381: match: (mlist p ... q) never matches

Issue #381. Branch `patch/381-match-mlist-after-repeat`. Files: `racket/collects/racket/match/parse.rkt`.

## Problem

`(match (mcons 1 (mcons 2 '())) [(mlist a ... b) b])` never matched. The part after `...` was parsed as a `list` pattern, and the rest of a mutable list is not a list.

## Patch

The rest is parsed as an `mlist` pattern. One word changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-381.rkt` | 5 of 9 checks fail | all 9 pass |
| `match/examples.rkt` in Racket's suite, new cases | fail | pass |

The first test also passes with this patch alone, on top of plain 9.4.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 15 fixes of the fourth batch. Median of 7 runs and the range (`fixes/bench-issue-381.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| (mlist a b ...), ns | 31.3 (29.4 to 42.0) | 32.4 (31.2 to 45.7) | +3.7% |
| (mlist a ... b), 3 elements, ns | 16.8 (15.4 to 19.2) | 47.2 (43.4 to 81.3) | +180.2% |
| (mlist a ... b), 30 elements, ns | 114 (104 to 148) | 516 (457 to 789) | +354.6% |
| (list a ... b), 30 elements, ns | 466 (456 to 736) | 476 (443 to 707) | +2.2% |

A pattern with `(mlist a ...)` or a fixed end doesn't change. A pattern with a part after `...` takes 30 ns longer for 3 elements and 0.4 microseconds longer for 30. Before, it failed at once, so there was nothing to do. The same `list` pattern takes about as long.

## Alternatives and tradeoffs

- **Reject such a pattern** with a syntax error. Clear, but the general code already handles it.
- **Tradeoff:** a clause that never matched can now match.

## Not tested

macOS, Windows, and Racket BC.
