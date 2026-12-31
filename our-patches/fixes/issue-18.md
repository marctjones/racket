# 18: treelist-take can return a list that breaks when it is added to

Issue #18. Branch `patch/18-treelist-take`. Files: `racket/collects/racket/treelist.rkt`.

## Problem

The list from `treelist-take` can look right and give wrong elements once something is added or appended.

```racket
(define a (treelist-append (vector->treelist (make-vector 1100 0)) (vector->treelist (make-vector 40 0))))
(treelist-ref (treelist-add (treelist-take a 1088) 'x) 1088) ; 0, should be 'x
```

The cause is that of #1: a dense node passed on the whole index to its child. A child with a table of sizes then recorded a last size that is too large.

## Patch

`treelist-take` passes on only the part of the index that applies within the child, with the helper function `subtree-index`.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-18.rkt` | 2 of 2 checks fail | all 2 pass |
| `treelist.rktl` in Racket's suite, new cases that take twice and then add | fail | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-18.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| treelist-take, dense, ns | 91.6 (76.3 to 100) | 81.0 (70.3 to 103) | -11.5% |
| treelist-take, after an append, ns | 79.6 (70.8 to 88.2) | 76.9 (73.1 to 89.0) | -3.5% |
| treelist-sublist, ns | 498 (443 to 552) | 480 (461 to 549) | -3.5% |

No measurable cost.

## Alternatives and tradeoffs

- **One patch for #1 and #18.** Shorter, but each can be reviewed and sent alone this way. They add the same helper function and merge cleanly.
- **Tradeoff:** none found.

## Not tested

macOS, Windows, and Racket BC.
