# 67: long vectors that differ late all get the same hash code

Issue #67. Branch `patch/67-vector-hash`. File: `racket/src/cs/rumble/hash-code.ss`.

## Problem

`equal-hash-code` limits its work so that nested data doesn't take forever. In a list, moving on to the next element doesn't count towards the limit. In a vector it
did, and the limit was reached after 64 elements. 2000 vectors of 65 that differ in the last element had one code, so a table with them as keys
is searched from end to end each time: 451 ms to fill instead of 1.2 ms. Someone who can choose the keys can use that.

## Patch

For a vector, moving on doesn't count either. Nesting still does, so nested, shared and cyclic data end as early as with lists.

## Tests, before and after

| Test | Without | With |
|---|---|---|
| `our-patches/tests/hash-long-vector.rkt` | fails: 1 code for 2000 vectors of 65, 100 and 1000 | passes |
| `hash.rktl` in Racket's suite, with 18 new cases | 9 fail | all pass |

Racket's own suite on the patched build, Linux x86_64: all pass but two, which fail in the same way without the patches: `old-make-zo.rkt` is outdated (#147), and `tests/net` needs a name server and a package that weren't there.

## Performance, before and after

Linux x86_64, 4 shared cores, the same configuration for both builds. The patched build has all nine patches of this batch. Median of 5 runs and the range (`fixes/bench-hash-long-vector.rkt`).

| | Before | After | Change of the median |
|---|---|---|---|
| 2000 vectors of 64 into a table, ms | 1.13 (1.11 to 2.16) | 1.14 (1.13 to 1.15) | +0.9% |
| 2000 vectors of 65 into a table, ms | 451 (447 to 538) | 1.23 (1.21 to 1.24) | -99.7% |
| 2000 vectors of 100 into a table, ms | 665 (658 to 709) | 1.79 (1.72 to 1.94) | -99.7% |
| hash code, vector of 3, ns | 21.8 (21.6 to 21.8) | 21.2 (21.0 to 21.9) | -2.7% |
| hash code, vector of 1000, ns | 2746 (2742 to 2807) | 3766 (3757 to 3805) | +37.1% |
| hash code, vector of 100,000, ns | 260604 (258309 to 264995) | 374891 (373911 to 378478) | +43.9% |
| hash code, 100 vectors of 2 in a vector, ns | 672 (664 to 678) | 1198 (1183 to 1253) | +78.4% |

Long vectors take 37% to 44% longer to hash, and the vector of 100 vectors 78%, because all of their elements are now looked at. The loop went over all of them before, too, without using them.

## Alternatives and tradeoffs

- **A higher limit.** It moves the fault to longer vectors.
- **Look at some elements over the whole length.** Constant time, but keys that differ elsewhere still collide, as strings did (#8).
- **Tradeoff:** codes of long vectors differ from those of plain 9.4. That matters only to a program that stores them.

## Not tested

Not changed: `fxvector`s and `flvector`s (they have a limit of their own), stencil vectors, and data that is nested on purpose to collide. macOS, Windows and Racket BC. The patches were built and tested together, not each branch by itself.
