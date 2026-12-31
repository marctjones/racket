# 17: treelist-add can return a broken list after an insert or append

Issue #17. Branch `patch/17-treelist-add`. Files: `racket/collects/racket/treelist.rkt`.

## Problem

After `treelist-insert` or `treelist-append`, adding elements at the end could give a list with wrong elements, or one that reads outside of a vector.

```racket
(define a (treelist-insert (for/treelist ([i 953]) i) 476 'x))
(define b (for/fold ([t a]) ([i 40]) (treelist-add t (+ 1000 i))))
(treelist-ref b 954) ; invalid memory reference
```

A node may leave out its table of sizes when all children but the last are full. `treelist-add` puts a new child after the last one when that one has no
room. "No room" is not the same as "full": a subtree with 32 children has no room although some of these children have fewer than 32 elements. The new node
still had no table, so lookups went to the wrong child.

## Patch

Both places that add a sibling now use a function `add-sibling`. It counts the last child when there is no table. If that child is not full, the new node gets a table.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/issue-17.rkt` | crashes at the first check | all 3 pass |
| `treelist.rktl` in Racket's suite, new cases that add after an append and an insert | invalid memory reference | pass |

The patch branch was also built by itself, and the first test passes there too.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all 14 fixes of this batch. Median of 7 runs and the range (`fixes/bench-issue-17.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| treelist-add, 3 elements, ns | 17.5 (16.7 to 31.8) | 17.2 (16.4 to 18.9) | -1.5% |
| treelist-add, 100,000 elements, ns | 68.8 (64.6 to 80.7) | 68.0 (62.1 to 70.9) | -1.1% |
| treelist-add, after an append, ns | 99.9 (91.3 to 188) | 100 (93.3 to 112) | +0.4% |
| build 100,000 elements with treelist-add, ms | 9.99 (9.71 to 16.3) | 10.3 (9.96 to 11.0) | +3.0% |
| treelist-ref after an append and 5,000 adds, ns | 20.8 (20.4 to 24.5) | 21.0 (20.2 to 33.0) | +0.7% |

No measurable cost. The count is made only when a new sibling is needed, at most once in 32 adds, and it goes down one path of the tree.

## Alternatives and tradeoffs

- **Keep the table in `set-sizes`,** which leaves it out for nodes whose last child is not full. That would cost memory and slower lookups for many lists that never grow.
- **Rebalance on add.** Better trees, but more work per add and a much larger change.
- **Tradeoff:** lists like this now have a table in some nodes, so a lookup there searches the table. The last row of the timings shows no difference.

## Not tested

macOS, Windows, and Racket BC.
