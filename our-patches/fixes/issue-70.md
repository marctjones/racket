# 70: `in-hash` is several times slower than `in-immutable-hash`

Issue #70. Branch `patch/70-in-hash-iteration`. Files: `racket/src/cs/rumble/hash.ss`, `hamt-stencil.ss`, `racket/collects/racket/private/for.rkt`.

## Problem

`in-hash` doesn't know what kind of table it gets. For an immutable table it used numbered positions, and each step searched for its number from the root of the tree. For a mutable
table, each step took a lock twice.

## Patch

For an immutable table, `in-hash` now uses the positions of `in-immutable-hash`, which remember the place in the tree. For a mutable table, a step takes no lock if the vector of entries is already long enough.

`in-immutable-hash` went through the tree in the opposite order of `in-hash`. The faster positions now follow the order of `in-hash`, so `in-hash` keeps its order and `in-immutable-hash` changes.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/in-hash-speed.rkt`: time against `in-immutable-hash`, and the order of each kind of iteration | fails: 4.5 times as long for an immutable table, 3.3 for a mutable one, and another order | passes |
| `hash.rktl` in Racket's suite, with 135 new cases | 12 fail, all about the order | all pass |

Racket's own suite on the patched build, Linux x86_64: the core files of `tests/racket` and the other test modules and collections pass, with these exceptions, which fail on plain 9.4 as well: `foreign-test.rktl` (one error message), `old-make-zo.rkt` (outdated, #147) and one file of `tests/net` (it needs a package that is not installed here).

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has the patches of the first batch and these eleven. Median of 5 runs and the range (`fixes/bench-in-hash-speed.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| in-hash, immutable, 10,000 keys, ms | 0.47 (0.47 to 0.77) | 0.13 (0.13 to 0.21) | -72.4% |
| in-immutable-hash, 10,000 keys, ms | 0.10 (0.10 to 0.17) | 0.11 (0.11 to 0.19) | +7.9% |
| in-hash, mutable, 10,000 keys, ms | 0.34 (0.34 to 0.34) | 0.13 (0.13 to 0.22) | -62.8% |
| in-mutable-hash, 10,000 keys, ms | 0.34 (0.34 to 0.34) | 0.13 (0.12 to 0.19) | -62.1% |
| in-hash, immutable, 2 keys, ns | 28.8 (28.5 to 29.5) | 31.8 (29.8 to 36.2) | +10.7% |
| in-hash, mutable, 2 keys, ns | 84.7 (84.2 to 85.0) | 47.1 (46.9 to 47.8) | -44.3% |

Three to four times faster for large tables. An immutable table with 2 keys costs 3 ns more, and `in-immutable-hash` itself is within the noise.

## Alternatives and tradeoffs

- **Keep the opposite order.** A smaller change, but then `in-hash` changes its order, and that changed an error message of the module system that Racket's own suite checks.
- **Tradeoff:** programs that depend on the order of `in-immutable-hash` see another one. The documentation promises none. Compiled files differ from those of plain 9.4 for the same reason.

## Not tested

macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
