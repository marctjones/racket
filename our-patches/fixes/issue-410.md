# 410: a splay tree filled in order takes quadratic time to loop over and to empty

Issue #410. The code is in the package `data-lib`, which is in a repository of its own and not in this one. So there is no branch; the patch is `fixes/issue-410.diff`. File: `data-lib/data/splay-tree.rkt`.

## Problem

A splay tree moves each key that is used to the root by turning pairs of nodes. When a node and its parent are both left children, or both right children, the parent must be turned above the grandparent first. The code
turned the node above the parent first. That also moves the node to the root, but leaves the path as long as it was, so the usual promise of logarithmic time on average is lost.

## Patch

The two turns change places.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/splay-order.rkt`: 16,000 keys take at most 24 times as long as 2,000, for a loop and for removal in order | fails: 70 to 75 times as long | passes |
| The same file: 400 rounds of 200 random operations on both kinds of tree, compared with a hash table | passes | passes |

The test needs `data-lib`, so `run.sh` and the workflow don't run it. The package's own tests were not run.

## Performance, before and after

Linux x86_64, 16,000 keys, middle one of 3 runs (`fixes/bench-splay-order.rkt`).

| | Before | After |
|---|---|---|
| Loop, keys added in order | 2,474 ms | 25 ms |
| Loop, keys added in random order | 27 ms | 24 ms |
| Remove all in order | 3,131 ms | 14 ms |
| Add in random order | 26 ms | 28 ms |
| Look up in random order | 21 ms | 23 ms |

## Alternatives and tradeoffs

None: this is the textbook definition, and the code's own comments refer to it. Use in random order is about 10% slower.

## To apply it

`patch -p1 < issue-410.diff` in the folder that holds `data-lib`, and then `raco make` on the changed file.

## Not tested

macOS and Windows. The code is the same on all systems.
