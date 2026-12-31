# 1: treelist-drop can return a broken list

Issue #1. Branch `patch/1-treelist-drop`. Files: `racket/collects/racket/treelist.rkt`.

## Problem

A list from `treelist-drop`, or `treelist-sublist`, can have wrong elements, or read memory outside of a vector, because the library uses
unsafe vector access. It takes two steps, such as an append or a drop and then another drop.

```racket
(define a (for/treelist ([i 1200]) i))
(define j (treelist-append (treelist-take a 1100) (treelist-drop a 1060)))
(treelist->list (treelist-drop j 1200)) ; wrong elements
```

A tree list is a tree with up to 32 children per node. In a "leftwise dense" node all children but the last are full, so the child
is found by arithmetic on the bits of the index. Other nodes keep a table of sizes. When `treelist-drop` went from a dense node to a child, it
passed on the whole index. A dense child ignores the high bits, so this usually worked. A child with a table does not.

## Patch

A new function `subtree-index` keeps the bits of the index that apply within the child, and `treelist-drop` passes on only those.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-1.rkt` | crashes at the first check | all 3 pass |
| `treelist.rktl` in Racket's suite, new cases that drop twice from lists of 100 to 40,000 elements | invalid memory reference | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-1.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| treelist-drop, dense, ns | 271 (245 to 286) | 272 (249 to 310) | +0.6% |
| treelist-drop, after an append, ns | 225 (204 to 237) | 215 (208 to 360) | -4.6% |
| treelist-rest, 100,000 elements, ns | 396 (383 to 595) | 386 (358 to 627) | -2.6% |

No measurable cost: one more bit operation per level.

## Alternatives and tradeoffs

- **Mask inside the child** when it has a table. Then every function that looks things up has to do it, and a wrong index that is passed in stays hidden.
- **Tradeoff:** none found. #18 is the same mistake in `treelist-take`; its branch adds the same helper function, and the two merge cleanly.

## Not tested

macOS, Windows, and Racket BC.
